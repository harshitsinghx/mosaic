import 'dart:async';
import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'room_images.dart';
import 'room_utils.dart';
import 'stroke_rules.dart';

/// Result returned to each caller after a micro-batched stroke write.
class BatchedStrokeOutcome {
  final PublicStroke? stroke;
  final bool shouldBroadcast;
  final bool alreadyUndone;
  final int roomId;
  final bool isExpired;

  const BatchedStrokeOutcome({
    required this.stroke,
    required this.shouldBroadcast,
    required this.roomId,
    this.alreadyUndone = false,
    this.isExpired = false,
  });
}

class _QueuedStroke {
  final int seq;
  final String normalizedCode;
  final String cleanedToken;
  final String gestureId;
  final String clientStrokeId;
  final String normalizedColor;
  final double width;
  final List<StrokePoint> points;
  final String pointsJson;
  final String? fillData;
  final DateTime createdAt;
  final DateTime graceCutoff;
  final Completer<BatchedStrokeOutcome> completer = Completer();

  _QueuedStroke({
    required this.seq,
    required this.normalizedCode,
    required this.cleanedToken,
    required this.gestureId,
    required this.clientStrokeId,
    required this.normalizedColor,
    required this.width,
    required this.points,
    required this.pointsJson,
    required this.fillData,
    required this.createdAt,
    required this.graceCutoff,
  });

  Map<String, dynamic> toBatchRow() => {
    'seq': seq,
    'token': cleanedToken,
    'gestureId': gestureId,
    'clientStrokeId': clientStrokeId,
    'color': normalizedColor,
    'width': width,
    'points': pointsJson,
    'fillData': fillData,
    'createdAt': createdAt.toIso8601String(),
    'graceCutoff': graceCutoff.toIso8601String(),
  };
}

/// Coalesces concurrent stroke writes per room into a single atomic PostgreSQL
/// CTE commit (~every 12 ms or 32 strokes), collapsing up to 16+ simultaneous
/// player commits into ~1 disk fsync per frame while preserving every per-row
/// check (token, room state, `endsAt + 1s`, tile ownership, undo tombstones,
/// and duplicate idempotency).
///
/// Always executes the DB query on the active caller's [Session] (never reuses
/// a closed session from another request).
abstract final class StrokeWriteBatcher {
  static const Duration flushDelay = Duration.zero;
  static const int maxBatchSize = 64;

  static final Map<String, _RoomStrokeQueue> _queues = {};

  static Future<BatchedStrokeOutcome> enqueue(
    Session session, {
    required String normalizedCode,
    required String cleanedToken,
    required StrokeInput stroke,
  }) {
    final queue = _queues.putIfAbsent(
      normalizedCode,
      () => _RoomStrokeQueue(normalizedCode, () {
        _queues.remove(normalizedCode);
      }),
    );
    return queue.enqueue(
      session,
      cleanedToken: cleanedToken,
      stroke: stroke,
    );
  }
}

class _RoomStrokeQueue {
  _RoomStrokeQueue(this._normalizedCode, this._onEmpty);

  final String _normalizedCode;
  final void Function() _onEmpty;

  final List<_QueuedStroke> _pending = [];
  int _nextSeq = 1;
  bool _flushScheduled = false;
  bool _flushing = false;
  Session? _leaderSession;
  Timer? _timer;

  Future<BatchedStrokeOutcome> enqueue(
    Session session, {
    required String cleanedToken,
    required StrokeInput stroke,
  }) {
    final now = DateTime.now().toUtc();
    final item = _QueuedStroke(
      seq: _nextSeq++,
      normalizedCode: _normalizedCode,
      cleanedToken: cleanedToken,
      gestureId: stroke.gestureId.trim(),
      clientStrokeId: stroke.clientStrokeId.trim(),
      normalizedColor: StrokeRules.normalizeColor(stroke.color),
      width: stroke.width,
      points: stroke.points,
      pointsJson: jsonEncode(stroke.points.map((p) => p.toJson()).toList()),
      fillData: stroke.fillData,
      createdAt: now,
      graceCutoff: now.subtract(RoomImages.strokeGracePeriod),
    );
    _pending.add(item);

    // If no flush is currently running, this caller becomes the leader whose
    // live Session executes the batch DB query. If a flush is currently in
    // flight, remember the first waiter's live Session for the immediate next wave.
    if (!_flushing && _leaderSession == null) {
      _leaderSession = session;
      _scheduleFlush();
    } else if (_flushing && _nextLeaderSession == null) {
      _nextLeaderSession = session;
    } else if (!_flushing &&
        _pending.length >= StrokeWriteBatcher.maxBatchSize) {
      _timer?.cancel();
      _timer = null;
      unawaited(_flushNow());
    }

    return item.completer.future;
  }

  void _scheduleFlush() {
    if (_flushScheduled) return;
    _flushScheduled = true;
    _timer = Timer(StrokeWriteBatcher.flushDelay, () {
      _timer = null;
      unawaited(_flushNow());
    });
  }

  Future<void> _flushNow() async {
    _flushScheduled = false;
    final session = _leaderSession;
    _leaderSession = null;

    if (session == null || _pending.isEmpty) {
      if (_pending.isEmpty && !_flushing) {
        _onEmpty();
      }
      return;
    }

    _flushing = true;
    final batch = List<_QueuedStroke>.from(_pending);
    _pending.clear();

    try {
      await _executeBatch(session, batch);
    } catch (error, stackTrace) {
      for (final item in batch) {
        if (!item.completer.isCompleted) {
          item.completer.completeError(error, stackTrace);
        }
      }
    } finally {
      _flushing = false;
      if (_pending.isNotEmpty) {
        // Items arrived while flushing: execute the next wave right away using
        // the current leader session? Wait: never reuse a session that may be
        // closing — instead complete items sequentially only if we have a live
        // session? Better: let the caller wait via the direct next flush using
        // our own check: each caller passes its own live Session in `_nextLeader`.
        final nextLeader = _nextLeaderSession;
        _nextLeaderSession = null;
        if (nextLeader != null) {
          _leaderSession = nextLeader;
          unawaited(_flushNow());
        }
      } else {
        _nextLeaderSession = null;
        _onEmpty();
      }
    }
  }

  Session? _nextLeaderSession;

  Future<void> _executeBatch(
    Session session,
    List<_QueuedStroke> batch,
  ) async {
    final batchJson = jsonEncode(batch.map((b) => b.toBatchRow()).toList());

    final rows = await session.db.unsafeQuery(
      '''
      WITH input_rows AS (
        SELECT
          (x."seq")::int AS seq,
          x."token" AS token,
          x."gestureId" AS gesture_id,
          x."clientStrokeId" AS client_stroke_id,
          x."color" AS color,
          (x."width")::double precision AS width,
          x."points" AS points_text,
          x."fillData" AS fill_data,
          (x."createdAt")::timestamp AS created_at,
          (x."graceCutoff")::timestamp AS grace_cutoff
        FROM json_to_recordset(CAST(@batch AS json)) AS x(
          "seq" int,
          "token" text,
          "gestureId" text,
          "clientStrokeId" text,
          "color" text,
          "width" double precision,
          "points" text,
          "fillData" text,
          "createdAt" text,
          "graceCutoff" text
        )
        ORDER BY (x."seq")::int
      ),
      locked_room AS (
        SELECT r."id", r."state", r."endsAt"
        FROM "room" r
        WHERE r."joinCode" = @joinCode
        FOR SHARE OF r
      ),
      auth AS (
        SELECT
          ir.seq,
          ir.token,
          ir.gesture_id,
          ir.client_stroke_id,
          ir.color,
          ir.width,
          ir.points_text,
          ir.fill_data,
          ir.created_at,
          ir.grace_cutoff,
          r."id" AS room_id,
          r."state" AS room_state,
          r."endsAt" AS ends_at,
          p."id" AS participant_id,
          p."token" AS participant_token,
          p."tileIndex" AS tile_index,
          EXISTS (
            SELECT 1 FROM "undone_gesture" ug
            WHERE ug."roomId" = r."id"
              AND ug."participantId" = p."id"
              AND ug."gestureId" = ir.gesture_id
          ) AS already_undone
        FROM input_rows ir
        LEFT JOIN locked_room r ON true
        LEFT JOIN "participant" p
          ON p."roomId" = r."id" AND p."token" = ir.token
      ),
      ins AS (
        INSERT INTO "stroke" (
          "roomId", "participantId", "tileIndex", "gestureId",
          "clientStrokeId", "color", "width", "points", "fillData", "createdAt"
        )
        SELECT
          a.room_id, a.participant_id, a.tile_index, a.gesture_id,
          a.client_stroke_id, a.color, a.width, CAST(a.points_text AS json),
          a.fill_data, a.created_at
        FROM auth a
        WHERE a.room_id IS NOT NULL
          AND a.room_state = 'live'
          AND (a.ends_at IS NULL OR a.ends_at >= a.grace_cutoff)
          AND a.participant_id IS NOT NULL
          AND a.tile_index IS NOT NULL
          AND NOT a.already_undone
        ORDER BY a.seq
        ON CONFLICT ("roomId", "participantId", "clientStrokeId") DO NOTHING
        RETURNING "id", "roomId", "participantId", "clientStrokeId", "createdAt"
      )
      SELECT
        a.seq,
        a.room_id,
        a.room_state,
        a.ends_at,
        a.participant_id,
        a.participant_token,
        a.tile_index,
        a.already_undone,
        i."id" AS inserted_id,
        i."createdAt" AS inserted_created_at
      FROM auth a
      LEFT JOIN ins i
        ON i."roomId" = a.room_id
       AND i."participantId" = a.participant_id
       AND i."clientStrokeId" = a.client_stroke_id
      ORDER BY a.seq
      ''',
      parameters: QueryParameters.named({
        'joinCode': _normalizedCode,
        'batch': batchJson,
      }),
    );

    final bySeq = <int, Map<String, dynamic>>{};
    for (final r in rows) {
      final map = r.toColumnMap();
      bySeq[map['seq'] as int] = map;
    }

    for (final item in batch) {
      final row = bySeq[item.seq];
      if (row == null || row['room_id'] == null) {
        item.completer.completeError(
          RoomException(
            code: RoomErrorCode.roomNotFound,
            message: 'Room "$_normalizedCode" was not found.',
          ),
        );
        continue;
      }

      final roomId = row['room_id'] as int;
      final roomState = RoomState.fromJson(row['room_state'] as String);
      if (roomState == RoomState.waiting) {
        item.completer.completeError(
          RoomException(
            code: RoomErrorCode.roomNotWaiting,
            message: 'The game has not started yet.',
          ),
        );
        continue;
      }
      if (roomState == RoomState.ended) {
        item.completer.completeError(
          RoomException(
            code: RoomErrorCode.roomEnded,
            message: 'This game has already ended.',
          ),
        );
        continue;
      }

      final endsAtRaw = row['ends_at'];
      final endsAt = endsAtRaw is DateTime
          ? (endsAtRaw.isUtc ? endsAtRaw : endsAtRaw.toUtc())
          : null;
      if (endsAt != null &&
          item.createdAt.isAfter(endsAt.add(RoomImages.strokeGracePeriod))) {
        item.completer.complete(
          BatchedStrokeOutcome(
            stroke: null,
            shouldBroadcast: false,
            roomId: roomId,
            isExpired: true,
          ),
        );
        continue;
      }

      final participantId = row['participant_id'] as int?;
      final participantToken = row['participant_token'] as String?;
      if (participantId == null ||
          participantToken == null ||
          !RoomUtils.constantTimeEquals(participantToken, item.cleanedToken)) {
        item.completer.completeError(
          RoomException(
            code: RoomErrorCode.unauthorized,
            message: 'Player session is invalid.',
          ),
        );
        continue;
      }

      final tileIndex = row['tile_index'] as int?;
      if (tileIndex == null) {
        item.completer.completeError(
          RoomException(
            code: RoomErrorCode.spectatorCannotDraw,
            message: 'Spectators cannot draw on tiles.',
          ),
        );
        continue;
      }

      if (row['already_undone'] == true) {
        item.completer.complete(
          BatchedStrokeOutcome(
            stroke: null,
            shouldBroadcast: false,
            alreadyUndone: true,
            roomId: roomId,
          ),
        );
        continue;
      }

      final insertedId = row['inserted_id'] as int?;
      if (insertedId != null) {
        final createdAtRaw = row['inserted_created_at'] as DateTime;
        item.completer.complete(
          BatchedStrokeOutcome(
            stroke: PublicStroke(
              id: insertedId,
              tileIndex: tileIndex,
              gestureId: item.gestureId,
              clientStrokeId: item.clientStrokeId,
              color: item.normalizedColor,
              width: item.width,
              points: item.points,
              fillData: item.fillData,
              createdAt: createdAtRaw.isUtc
                  ? createdAtRaw
                  : createdAtRaw.toUtc(),
            ),
            shouldBroadcast: true,
            roomId: roomId,
          ),
        );
      } else {
        // Rare duplicate clientStrokeId retry -> caller falls back to lookup.
        item.completer.complete(
          BatchedStrokeOutcome(
            stroke: null,
            shouldBroadcast: false,
            roomId: roomId,
          ),
        );
      }
    }
  }
}
