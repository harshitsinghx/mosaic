import 'dart:async';
import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'reveal_hub.dart';
import 'room_images.dart';
import 'room_utils.dart';
import 'stroke_batcher.dart';
import 'stroke_rules.dart';

/// Manages same-room party game lobbies: creating rooms, joining (including
/// late joining), starting with a picture + countdown timer, live drawing,
/// reveal/ending (lazy auto-finish without future calls), and host moderation
/// without exposing tokens.
class RoomEndpoint extends Endpoint {
  static const int _maxJoinCodeAttempts = 5;

  /// Creates a new waiting room, deletes rooms older than 24 hours, and
  /// returns the join code plus the host's private token.
  Future<CreatedRoom> createRoom(Session session) async {
    final now = DateTime.now().toUtc();
    final cutoff = now.subtract(RoomUtils.roomTtl);

    // Opportunistic cleanup: participants and strokes cascade-delete via FK.
    await Room.db.deleteWhere(
      session,
      where: (t) => t.createdAt < cutoff,
    );

    final hostToken = RoomUtils.generateToken();
    Room? created;

    for (var attempt = 0; attempt < _maxJoinCodeAttempts; attempt++) {
      final candidate = RoomUtils.generateJoinCode();
      try {
        created = await Room.db.insertRow(
          session,
          Room(
            joinCode: candidate,
            state: RoomState.waiting,
            createdAt: now,
            hostToken: hostToken,
          ),
        );
        break;
      } on DatabaseQueryException catch (e) {
        if (e.code == '23505' && attempt < _maxJoinCodeAttempts - 1) {
          continue;
        }
        rethrow;
      }
    }

    if (created == null) {
      throw StateError('Failed to allocate a unique room join code.');
    }

    final joinBaseUrl = RoomUtils.resolveJoinBaseUrl(
      session.serverpod.config.webServer,
    );

    return CreatedRoom(
      joinCode: created.joinCode,
      state: created.state,
      createdAt: created.createdAt,
      hostToken: created.hostToken,
      joinBaseUrl: joinBaseUrl,
    );
  }

  /// Verifies [hostToken] and starts a waiting room with [imageKey] and a
  /// round timer of [durationSeconds] (60, 90, or 120).
  Future<RoomSnapshot> startRoom(
    Session session,
    String code,
    String hostToken,
    String imageKey,
    int durationSeconds,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedImageKey = imageKey.trim();
    if (!RoomImages.isValidImageKey(cleanedImageKey)) {
      throw RoomException(
        code: RoomErrorCode.invalidImageKey,
        message: 'Choose a valid picture to start the game.',
      );
    }

    if (!RoomImages.isValidDuration(durationSeconds)) {
      throw RoomException(
        code: RoomErrorCode.invalidDuration,
        message: 'Choose a round timer of 60, 90, or 120 seconds.',
      );
    }

    final cleanedToken = hostToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Only the host can start this room.',
      );
    }

    final now = DateTime.now().toUtc();
    final endsAt = now.add(Duration(seconds: durationSeconds));

    final snapshot = await session.db.transaction((tx) async {
      final room = await Room.db.findFirstRow(
        session,
        where: (t) => t.joinCode.equals(normalizedCode),
        lockMode: LockMode.forUpdate,
        transaction: tx,
      );

      if (room == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      if (!RoomUtils.constantTimeEquals(room.hostToken, cleanedToken)) {
        throw RoomException(
          code: RoomErrorCode.unauthorized,
          message: 'Only the host can start this room.',
        );
      }

      if (room.state == RoomState.ended) {
        throw RoomException(
          code: RoomErrorCode.roomEnded,
          message: 'This room has already ended.',
        );
      }

      if (room.state != RoomState.waiting) {
        throw RoomException(
          code: RoomErrorCode.roomNotWaiting,
          message: 'This game has already started.',
        );
      }

      final participants = await Participant.db.find(
        session,
        where: (t) => t.roomId.equals(room.id!),
        orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
        transaction: tx,
      );

      if (participants.length < RoomImages.minPlayersToStart) {
        throw RoomException(
          code: RoomErrorCode.notEnoughPlayers,
          message:
              'Need at least ${RoomImages.minPlayersToStart} players to start.',
        );
      }

      final grid = RoomImages.chooseGrid(participants.length);
      final updatedParticipants = <Participant>[];
      final maxAssigned = participants.length < RoomImages.maxTiles
          ? participants.length
          : RoomImages.maxTiles;

      for (var i = 0; i < participants.length; i++) {
        final participant = participants[i];
        if (i < maxAssigned) {
          final updated = await Participant.db.updateRow(
            session,
            participant.copyWith(tileIndex: i),
            transaction: tx,
          );
          updatedParticipants.add(updated);
        } else {
          updatedParticipants.add(participant);
        }
      }

      final updatedRoom = await Room.db.updateRow(
        session,
        room.copyWith(
          state: RoomState.live,
          imageKey: cleanedImageKey,
          rows: grid.rows,
          cols: grid.cols,
          startedAt: now,
          durationSeconds: durationSeconds,
          endsAt: endsAt,
        ),
        transaction: tx,
      );

      return _buildSnapshot(updatedRoom, updatedParticipants, now);
    });

    await session.messages.postMessage(
      RoomUtils.roomChannel(normalizedCode),
      snapshot,
    );

    return snapshot;
  }

  /// Verifies [hostToken] and ends a live room (for timer expiry or "End now").
  /// Safe to call multiple times: if already ended, returns the current state.
  Future<RoomSnapshot> finishRoom(
    Session session,
    String code,
    String hostToken,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = hostToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Only the host can end this room.',
      );
    }

    final now = DateTime.now().toUtc();
    var didTransition = false;

    final snapshot = await session.db.transaction((tx) async {
      final room = await Room.db.findFirstRow(
        session,
        where: (t) => t.joinCode.equals(normalizedCode),
        lockMode: LockMode.forUpdate,
        transaction: tx,
      );

      if (room == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      if (!RoomUtils.constantTimeEquals(room.hostToken, cleanedToken)) {
        throw RoomException(
          code: RoomErrorCode.unauthorized,
          message: 'Only the host can end this room.',
        );
      }

      if (room.state == RoomState.waiting) {
        throw RoomException(
          code: RoomErrorCode.roomNotWaiting,
          message: 'This game has not started yet.',
        );
      }

      Room effectiveRoom = room;
      if (room.state == RoomState.live) {
        effectiveRoom = await Room.db.updateRow(
          session,
          room.copyWith(state: RoomState.ended, endedAt: now),
          transaction: tx,
        );
        didTransition = true;
      }

      final participants = await Participant.db.find(
        session,
        where: (t) => t.roomId.equals(room.id!),
        orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
        transaction: tx,
      );

      return _buildSnapshot(effectiveRoom, participants, now);
    });

    if (didTransition) {
      await session.messages.postMessage(
        RoomUtils.roomChannel(normalizedCode),
        snapshot,
      );
    }

    return snapshot;
  }

  /// Verifies [hostToken], deletes all strokes on [tileIndex], and notifies
  /// watchers live so both host and player clear the tile.
  Future<void> clearTile(
    Session session,
    String code,
    String hostToken,
    int tileIndex,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = hostToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Only the host can clear tiles.',
      );
    }

    await session.db.transaction((tx) async {
      final room = await Room.db.findFirstRow(
        session,
        where: (t) => t.joinCode.equals(normalizedCode),
        lockMode: LockMode.forUpdate,
        transaction: tx,
      );

      if (room == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      if (!RoomUtils.constantTimeEquals(room.hostToken, cleanedToken)) {
        throw RoomException(
          code: RoomErrorCode.unauthorized,
          message: 'Only the host can clear tiles.',
        );
      }

      if (room.state == RoomState.waiting) {
        throw RoomException(
          code: RoomErrorCode.roomNotWaiting,
          message: 'This game has not started yet.',
        );
      }
      if (room.state == RoomState.ended) {
        throw RoomException(
          code: RoomErrorCode.roomEnded,
          message: 'This game has already ended.',
        );
      }

      final totalTiles = (room.rows ?? 0) * (room.cols ?? 0);
      if (tileIndex < 0 || tileIndex >= totalTiles) {
        throw RoomException(
          code: RoomErrorCode.invalidTile,
          message: 'That tile does not exist in this room.',
        );
      }

      await Stroke.db.deleteWhere(
        session,
        where: (t) => t.roomId.equals(room.id!) & t.tileIndex.equals(tileIndex),
        transaction: tx,
      );
    });

    await session.messages.postMessage(
      StrokeRules.drawChannel(normalizedCode),
      DrawingEvent(
        type: DrawingEventType.tileCleared,
        clearedTileIndex: tileIndex,
      ),
    );
  }

  /// Verifies [hostToken], removes a participant (cascade-deleting their
  /// strokes so their token stops working immediately and their tile becomes
  /// free), and broadcasts updated room + drawing events.
  Future<RoomSnapshot> removePlayer(
    Session session,
    String code,
    String hostToken,
    int participantId,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = hostToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Only the host can remove players.',
      );
    }

    final now = DateTime.now().toUtc();

    final result = await session.db.transaction((tx) async {
      final room = await Room.db.findFirstRow(
        session,
        where: (t) => t.joinCode.equals(normalizedCode),
        lockMode: LockMode.forUpdate,
        transaction: tx,
      );

      if (room == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      if (!RoomUtils.constantTimeEquals(room.hostToken, cleanedToken)) {
        throw RoomException(
          code: RoomErrorCode.unauthorized,
          message: 'Only the host can remove players.',
        );
      }

      final participant = await Participant.db.findFirstRow(
        session,
        where: (t) => t.id.equals(participantId) & t.roomId.equals(room.id!),
        transaction: tx,
      );

      if (participant == null) {
        throw RoomException(
          code: RoomErrorCode.unauthorized,
          message: 'Player not found in this room.',
        );
      }

      final freedTileIndex = participant.tileIndex;
      await Participant.db.deleteRow(session, participant, transaction: tx);

      final remaining = await Participant.db.find(
        session,
        where: (t) => t.roomId.equals(room.id!),
        orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
        transaction: tx,
      );

      return (
        freedTileIndex: freedTileIndex,
        snapshot: _buildSnapshot(room, remaining, now),
      );
    });

    final freedTile = result.freedTileIndex;
    if (freedTile != null) {
      await session.messages.postMessage(
        StrokeRules.drawChannel(normalizedCode),
        DrawingEvent(
          type: DrawingEventType.tileCleared,
          clearedTileIndex: freedTile,
        ),
      );
    }

    await session.messages.postMessage(
      RoomUtils.roomChannel(normalizedCode),
      result.snapshot,
    );

    return result.snapshot;
  }

  /// Verifies [hostToken] so a refreshed host browser restores the lobby, game,
  /// or reveal screen without exposing tokens.
  Future<HostRoomSession> resumeHost(
    Session session,
    String code,
    String hostToken,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = hostToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Host session is invalid.',
      );
    }

    final room = await Room.db.findFirstRow(
      session,
      where: (t) => t.joinCode.equals(normalizedCode),
    );
    if (room == null) {
      throw RoomException(
        code: RoomErrorCode.roomNotFound,
        message: 'Room "$normalizedCode" was not found.',
      );
    }

    if (!RoomUtils.constantTimeEquals(room.hostToken, cleanedToken)) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Host session is invalid.',
      );
    }

    final effectiveRoom = await _autoFinishIfExpired(session, room);

    final participants = await Participant.db.find(
      session,
      where: (t) => t.roomId.equals(effectiveRoom.id!),
      orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
    );

    final now = DateTime.now().toUtc();
    return HostRoomSession(
      joinCode: effectiveRoom.joinCode,
      state: effectiveRoom.state,
      createdAt: effectiveRoom.createdAt,
      joinBaseUrl: RoomUtils.resolveJoinBaseUrl(
        session.serverpod.config.webServer,
      ),
      snapshot: _buildSnapshot(effectiveRoom, participants, now),
    );
  }

  /// Validates input, adds a participant to a waiting or live room (assigning
  /// the first free tile to late joiners when available, else spectator),
  /// broadcasts the updated token-free snapshot, and returns the player's own
  /// token. Ended rooms reject joins.
  Future<JoinedRoom> joinRoom(
    Session session,
    String code,
    String nickname,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final normalizedNickname = RoomUtils.normalizeNickname(nickname);
    if (!RoomUtils.isValidNickname(normalizedNickname)) {
      throw RoomException(
        code: RoomErrorCode.invalidNickname,
        message:
            'Nickname must be between 1 and ${RoomUtils.maxNicknameLength} characters.',
      );
    }

    final playerToken = RoomUtils.generateToken();
    final now = DateTime.now().toUtc();
    RoomSnapshot? expiredSnapshot;

    final result = await session.db.transaction((tx) async {
      var room = await Room.db.findFirstRow(
        session,
        where: (t) => t.joinCode.equals(normalizedCode),
        lockMode: LockMode.forUpdate,
        transaction: tx,
      );

      if (room == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      if (_isExpired(room, now)) {
        room = await Room.db.updateRow(
          session,
          room.copyWith(state: RoomState.ended, endedAt: now),
          transaction: tx,
        );
        final existing = await Participant.db.find(
          session,
          where: (t) => t.roomId.equals(room!.id!),
          orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
          transaction: tx,
        );
        expiredSnapshot = _buildSnapshot(room, existing, now);
        return null;
      }

      if (room.state == RoomState.ended) {
        throw RoomException(
          code: RoomErrorCode.roomEnded,
          message: 'This room has already ended.',
        );
      }

      final existingPlayers = await Participant.db.find(
        session,
        where: (t) => t.roomId.equals(room!.id!),
        orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
        transaction: tx,
      );

      if (existingPlayers.length >= RoomUtils.maxParticipantsPerRoom) {
        throw RoomException(
          code: RoomErrorCode.roomFull,
          message:
              'This room is full (max ${RoomUtils.maxParticipantsPerRoom} players).',
        );
      }

      final lowerNickname = normalizedNickname.toLowerCase();
      final isTaken = existingPlayers.any(
        (p) => p.nickname.toLowerCase() == lowerNickname,
      );
      if (isTaken) {
        throw RoomException(
          code: RoomErrorCode.nicknameTaken,
          message:
              'Someone named "$normalizedNickname" is already in this room.',
        );
      }

      int? assignedTile;
      if (room.state == RoomState.live &&
          room.rows != null &&
          room.cols != null) {
        assignedTile = RoomImages.firstFreeTileIndex(
          rows: room.rows!,
          cols: room.cols!,
          assignedIndices: existingPlayers.map((p) => p.tileIndex),
        );
      }

      final inserted = await Participant.db.insertRow(
        session,
        Participant(
          roomId: room.id!,
          nickname: normalizedNickname,
          token: playerToken,
          joinedAt: now,
          tileIndex: assignedTile,
        ),
        transaction: tx,
      );

      final allParticipants = [...existingPlayers, inserted];
      final snapshot = _buildSnapshot(room, allParticipants, now);

      final joined = JoinedRoom(
        joinCode: room.joinCode,
        state: room.state,
        nickname: inserted.nickname,
        playerToken: inserted.token,
        joinedAt: inserted.joinedAt,
        imageKey: room.imageKey,
        rows: room.rows,
        cols: room.cols,
        tileIndex: inserted.tileIndex,
        durationSeconds: room.durationSeconds,
        endsAt: room.endsAt,
        endedAt: room.endedAt,
        serverNow: now,
      );

      return (snapshot: snapshot, joined: joined);
    });

    if (expiredSnapshot != null) {
      await session.messages.postMessage(
        RoomUtils.roomChannel(normalizedCode),
        expiredSnapshot!,
      );
      throw RoomException(
        code: RoomErrorCode.roomEnded,
        message: 'This room has already ended.',
      );
    }

    await session.messages.postMessage(
      RoomUtils.roomChannel(normalizedCode),
      result!.snapshot,
    );

    return result.joined;
  }

  /// Verifies [playerToken] for [code] and returns only that player's own
  /// assignment (tile index, spectator status, and timer metadata).
  Future<PlayerAssignment> getMyTile(
    Session session,
    String code,
    String playerToken,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = playerToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Player session is invalid.',
      );
    }

    final room = await Room.db.findFirstRow(
      session,
      where: (t) => t.joinCode.equals(normalizedCode),
    );
    if (room == null) {
      throw RoomException(
        code: RoomErrorCode.roomNotFound,
        message: 'Room "$normalizedCode" was not found.',
      );
    }

    final effectiveRoom = await _autoFinishIfExpired(session, room);

    final participant = await Participant.db.findFirstRow(
      session,
      where: (t) =>
          t.roomId.equals(effectiveRoom.id!) & t.token.equals(cleanedToken),
    );

    if (participant == null ||
        !RoomUtils.constantTimeEquals(participant.token, cleanedToken)) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Player session is invalid.',
      );
    }

    final isSpectator =
        effectiveRoom.state != RoomState.waiting &&
        participant.tileIndex == null;

    return PlayerAssignment(
      joinCode: effectiveRoom.joinCode,
      state: effectiveRoom.state,
      nickname: participant.nickname,
      joinedAt: participant.joinedAt,
      imageKey: effectiveRoom.imageKey,
      rows: effectiveRoom.rows,
      cols: effectiveRoom.cols,
      tileIndex: participant.tileIndex,
      isSpectator: isSpectator,
      durationSeconds: effectiveRoom.durationSeconds,
      endsAt: effectiveRoom.endsAt,
      endedAt: effectiveRoom.endedAt,
      serverNow: DateTime.now().toUtc(),
    );
  }

  /// Streams the current lobby state first (including `state`, timer fields,
  /// `serverNow`, grid, `imageKey`, and each player's `tileIndex`) and then
  /// every subsequent change without missing events.
  Stream<RoomSnapshot> watchRoom(Session session, String code) async* {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final channel = RoomUtils.roomChannel(normalizedCode);
    final updates = StreamController<RoomSnapshot>();
    void onRoomUpdate(SerializableModel message) {
      if (message is RoomSnapshot && !updates.isClosed) {
        updates.add(message);
      }
    }

    session.messages.addListener(channel, onRoomUpdate);
    try {
      final initial = await _fetchSnapshot(session, normalizedCode);
      if (initial == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      var lastSignature = _snapshotSignature(initial);
      var lastMaxPlayerId = _maxPlayerId(initial);
      var lastState = initial.state;

      yield initial;

      await for (final update in updates.stream) {
        final signature = _snapshotSignature(update);
        final maxId = _maxPlayerId(update);

        if (signature == lastSignature) continue;
        // Do not drop updates when a player was removed (fewer players).
        if (update.state == lastState &&
            maxId < lastMaxPlayerId &&
            update.playerCount >= lastMaxPlayerId) {
          continue;
        }

        lastSignature = signature;
        lastMaxPlayerId = maxId;
        lastState = update.state;

        yield update;
      }
    } finally {
      session.messages.removeListener(channel, onRoomUpdate);
      if (!updates.isClosed) {
        unawaited(updates.close());
      }
    }
  }

  /// Validates and persists a drawing stroke for the verified player's own
  /// tile, enforcing the `endsAt + 1s` timer limit and ignoring duplicates.
  ///
  /// Returns `null` if the stroke's `gestureId` has already been undone (so
  /// in-flight segments never reappear after an undo).
  Future<PublicStroke?> addStroke(
    Session session,
    String code,
    String playerToken,
    StrokeInput stroke,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = playerToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Player session is invalid.',
      );
    }

    final validationError = StrokeRules.validate(stroke);
    if (validationError != null) {
      throw RoomException(
        code: RoomErrorCode.invalidStroke,
        message: validationError,
      );
    }

    return _persistAndBroadcastStroke(
      session,
      normalizedCode: normalizedCode,
      cleanedToken: cleanedToken,
      stroke: stroke,
    );
  }

  /// Persistent single-connection input stream for live drawing uploads.
  ///
  /// Eliminates per-segment HTTP/RPC dispatch, header parsing, and session-log
  /// database writes while keeping every server check (token, room state,
  /// `endsAt + 1s`, tile ownership, undo tombstones, and duplicate idempotency)
  /// inside the same single atomic CTE query as [addStroke].
  ///
  /// Yields the acknowledged `clientStrokeId` (or `undone:<clientStrokeId>`
  /// when the gesture was already undone) in strict per-player arrival order.
  Stream<String> submitStrokes(
    Session session,
    String code,
    String playerToken,
    Stream<StrokeInput> strokes,
  ) async* {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = playerToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Player session is invalid.',
      );
    }

    await for (final input in strokes) {
      final validationError = StrokeRules.validate(input);
      if (validationError != null) {
        throw RoomException(
          code: RoomErrorCode.invalidStroke,
          message: validationError,
        );
      }

      final outcome = await StrokeWriteBatcher.enqueue(
        session,
        normalizedCode: normalizedCode,
        cleanedToken: cleanedToken,
        stroke: input,
      );

      if (outcome.isExpired) {
        final expiredRoom = await Room.db.findById(session, outcome.roomId);
        if (expiredRoom != null) {
          await _autoFinishIfExpired(session, expiredRoom);
        }
        throw RoomException(
          code: RoomErrorCode.timeUp,
          message: "Time's up! Drawing is locked.",
        );
      }

      if (outcome.shouldBroadcast && outcome.stroke != null) {
        await session.messages.postMessage(
          StrokeRules.drawChannel(normalizedCode),
          DrawingEvent(
            type: DrawingEventType.stroke,
            stroke: outcome.stroke,
          ),
        );
      }

      final strokeId = input.clientStrokeId.trim();
      yield outcome.alreadyUndone ? 'undone:$strokeId' : strokeId;
    }
  }

  Future<PublicStroke?> _persistAndBroadcastStroke(
    Session session, {
    required String normalizedCode,
    required String cleanedToken,
    required StrokeInput stroke,
  }) async {
    final gestureId = stroke.gestureId.trim();
    final strokeId = stroke.clientStrokeId.trim();
    final normalizedColor = StrokeRules.normalizeColor(stroke.color);
    final now = DateTime.now().toUtc();
    final graceCutoff = now.subtract(RoomImages.strokeGracePeriod);
    final fillData = stroke.fillData;
    final pointsJson = jsonEncode(
      stroke.points.map((p) => p.toJson()).toList(),
    );

    // Single atomic CTE query: verifies room, state, timer cutoff, player
    // token, tile assignment, and undo tombstone under FOR SHARE OF r, and
    // inserts the stroke in the SAME database round-trip (eliminating explicit
    // BEGIN / SELECT / INSERT / COMMIT overhead on the hot drawing path).
    final rows = await session.db.unsafeQuery(
      '''
      WITH auth AS (
        SELECT r."id" AS room_id,
               r."state" AS room_state,
               r."endsAt" AS ends_at,
               p."id" AS participant_id,
               p."token" AS participant_token,
               p."tileIndex" AS tile_index,
               EXISTS (
                 SELECT 1 FROM "undone_gesture" ug
                 WHERE ug."roomId" = r."id"
                   AND ug."participantId" = p."id"
                   AND ug."gestureId" = @gestureId
               ) AS already_undone
        FROM "room" r
        LEFT JOIN "participant" p
          ON p."roomId" = r."id" AND p."token" = @token
        WHERE r."joinCode" = @joinCode
        FOR SHARE OF r
      ),
      ins AS (
        INSERT INTO "stroke" (
          "roomId", "participantId", "tileIndex", "gestureId",
          "clientStrokeId", "color", "width", "points", "fillData", "createdAt"
        )
        SELECT
          a.room_id, a.participant_id, a.tile_index, @gestureId,
          @clientStrokeId, @color, @width, CAST(@points AS json), @fillData, @createdAt
        FROM auth a
        WHERE a.room_state = 'live'
          AND (a.ends_at IS NULL OR a.ends_at >= @graceCutoff)
          AND a.participant_id IS NOT NULL
          AND a.tile_index IS NOT NULL
          AND NOT a.already_undone
        ON CONFLICT ("roomId", "participantId", "clientStrokeId") DO NOTHING
        RETURNING "id", "createdAt"
      )
      SELECT
        a.room_id, a.room_state, a.ends_at, a.participant_id,
        a.participant_token, a.tile_index, a.already_undone,
        i."id" AS inserted_id, i."createdAt" AS inserted_created_at
      FROM auth a
      LEFT JOIN ins i ON true
      ''',
      parameters: QueryParameters.named({
        'joinCode': normalizedCode,
        'token': cleanedToken,
        'gestureId': gestureId,
        'clientStrokeId': strokeId,
        'color': normalizedColor,
        'width': stroke.width,
        'points': pointsJson,
        'fillData': fillData,
        'createdAt': now,
        'graceCutoff': graceCutoff,
      }),
    );

    if (rows.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.roomNotFound,
        message: 'Room "$normalizedCode" was not found.',
      );
    }

    final row = rows.first.toColumnMap();
    final roomId = row['room_id'] as int;
    final roomState = RoomState.fromJson(row['room_state'] as String);

    if (roomState == RoomState.waiting) {
      throw RoomException(
        code: RoomErrorCode.roomNotWaiting,
        message: 'The game has not started yet.',
      );
    }
    if (roomState == RoomState.ended) {
      throw RoomException(
        code: RoomErrorCode.roomEnded,
        message: 'This game has already ended.',
      );
    }

    final endsAtRaw = row['ends_at'];
    final endsAt = endsAtRaw is DateTime
        ? (endsAtRaw.isUtc ? endsAtRaw : endsAtRaw.toUtc())
        : null;
    if (endsAt != null &&
        now.isAfter(endsAt.add(RoomImages.strokeGracePeriod))) {
      final expiredRoom = await Room.db.findById(session, roomId);
      if (expiredRoom != null) {
        await _autoFinishIfExpired(session, expiredRoom);
      }
      throw RoomException(
        code: RoomErrorCode.timeUp,
        message: "Time's up! Drawing is locked.",
      );
    }

    final participantId = row['participant_id'] as int?;
    final participantToken = row['participant_token'] as String?;
    if (participantId == null ||
        participantToken == null ||
        !RoomUtils.constantTimeEquals(participantToken, cleanedToken)) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Player session is invalid.',
      );
    }

    final tileIndex = row['tile_index'] as int?;
    if (tileIndex == null) {
      throw RoomException(
        code: RoomErrorCode.spectatorCannotDraw,
        message: 'Spectators cannot draw on tiles.',
      );
    }

    if (row['already_undone'] == true) {
      // Ignore late in-flight segment belonging to an undone gesture.
      return null;
    }

    final insertedId = row['inserted_id'] as int?;
    if (insertedId != null) {
      final createdAtRaw = row['inserted_created_at'] as DateTime;
      final savedStroke = PublicStroke(
        id: insertedId,
        tileIndex: tileIndex,
        gestureId: gestureId,
        clientStrokeId: strokeId,
        color: normalizedColor,
        width: stroke.width,
        points: stroke.points,
        fillData: fillData,
        createdAt: createdAtRaw.isUtc ? createdAtRaw : createdAtRaw.toUtc(),
      );
      await session.messages.postMessage(
        StrokeRules.drawChannel(normalizedCode),
        DrawingEvent(
          type: DrawingEventType.stroke,
          stroke: savedStroke,
        ),
      );
      return savedStroke;
    }

    // Duplicate clientStrokeId retry: return existing row without rebroadcasting.
    final existing = await Stroke.db.findFirstRow(
      session,
      where: (t) =>
          t.roomId.equals(roomId) &
          t.participantId.equals(participantId) &
          t.clientStrokeId.equals(strokeId),
    );
    return existing != null ? _toPublicStroke(existing) : null;
  }

  /// Verifies [playerToken], records an idempotent tombstone for [gestureId],
  /// deletes all segments of that gesture belonging to the caller, and
  /// broadcasts `gestureUndone` live.
  ///
  /// Repeated or retried calls with the same [gestureId] are safe no-ops and
  /// will never undo a second gesture.
  Future<bool> undoGesture(
    Session session,
    String code,
    String playerToken,
    String gestureId,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = playerToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Player session is invalid.',
      );
    }

    final cleanedGestureId = gestureId.trim();
    if (!StrokeRules.isValidGestureId(cleanedGestureId)) {
      throw RoomException(
        code: RoomErrorCode.invalidStroke,
        message: 'Invalid gesture identifier.',
      );
    }

    final room = await Room.db.findFirstRow(
      session,
      where: (t) => t.joinCode.equals(normalizedCode),
    );
    if (room == null) {
      throw RoomException(
        code: RoomErrorCode.roomNotFound,
        message: 'Room "$normalizedCode" was not found.',
      );
    }

    if (room.state == RoomState.waiting) {
      throw RoomException(
        code: RoomErrorCode.roomNotWaiting,
        message: 'The game has not started yet.',
      );
    }

    final now = DateTime.now().toUtc();
    if (room.state == RoomState.ended) {
      throw RoomException(
        code: RoomErrorCode.roomEnded,
        message: 'This game has already ended.',
      );
    }
    if (_isExpired(room, now)) {
      await _autoFinishIfExpired(session, room);
      throw RoomException(
        code: RoomErrorCode.timeUp,
        message: "Time's up! Drawing is locked.",
      );
    }

    final participant = await Participant.db.findFirstRow(
      session,
      where: (t) => t.roomId.equals(room.id!) & t.token.equals(cleanedToken),
    );
    if (participant == null ||
        !RoomUtils.constantTimeEquals(participant.token, cleanedToken)) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Player session is invalid.',
      );
    }

    final tileIndex = participant.tileIndex;
    if (tileIndex == null) {
      throw RoomException(
        code: RoomErrorCode.spectatorCannotDraw,
        message: 'Spectators cannot undo strokes.',
      );
    }

    var newlyUndone = false;
    var removedCount = 0;

    await session.db.transaction((tx) async {
      final lockedRoom = await Room.db.findFirstRow(
        session,
        where: (t) => t.id.equals(room.id!),
        lockMode: LockMode.forUpdate,
        transaction: tx,
      );
      if (lockedRoom == null || lockedRoom.state == RoomState.ended) {
        throw RoomException(
          code: RoomErrorCode.roomEnded,
          message: 'This game has already ended.',
        );
      }

      final existingTombstone = await UndoneGesture.db.findFirstRow(
        session,
        where: (t) =>
            t.roomId.equals(room.id!) &
            t.participantId.equals(participant.id!) &
            t.gestureId.equals(cleanedGestureId),
        transaction: tx,
      );
      if (existingTombstone != null) {
        return;
      }

      await UndoneGesture.db.insertRow(
        session,
        UndoneGesture(
          roomId: room.id!,
          participantId: participant.id!,
          gestureId: cleanedGestureId,
          undoneAt: now,
        ),
        transaction: tx,
      );

      final deleted = await Stroke.db.deleteWhere(
        session,
        where: (t) =>
            t.roomId.equals(room.id!) &
            t.participantId.equals(participant.id!) &
            t.gestureId.equals(cleanedGestureId),
        transaction: tx,
      );
      removedCount = deleted.length;
      newlyUndone = true;
    });

    if (newlyUndone) {
      await session.messages.postMessage(
        StrokeRules.drawChannel(normalizedCode),
        DrawingEvent(
          type: DrawingEventType.gestureUndone,
          undoneTileIndex: tileIndex,
          undoneGestureId: cleanedGestureId,
        ),
      );
    }

    return removedCount > 0;
  }

  /// Streams saved strokes first and then live `DrawingEvent`s (`stroke` and
  /// `tileCleared`) without missing events.
  ///
  /// - While `waiting`/`live`: host sees all tiles; players see only their own
  ///   tile; spectators and outsiders are rejected.
  /// - Once `ended` (reveal): host, players, and spectators of that room may
  ///   read all tiles; outsiders remain rejected.
  Stream<DrawingEvent> watchDrawing(
    Session session,
    String code,
    String token,
  ) async* {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = token.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Session is invalid.',
      );
    }

    final channel = StrokeRules.drawChannel(normalizedCode);
    final updates = StreamController<DrawingEvent>();
    void onEvent(SerializableModel message) {
      if (message is DrawingEvent && !updates.isClosed) {
        updates.add(message);
      }
    }

    session.messages.addListener(channel, onEvent);
    try {
      final rawRoom = await Room.db.findFirstRow(
        session,
        where: (t) => t.joinCode.equals(normalizedCode),
      );
      if (rawRoom == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      final room = await _autoFinishIfExpired(session, rawRoom);
      final isEnded = room.state == RoomState.ended;
      final isHost = RoomUtils.constantTimeEquals(room.hostToken, cleanedToken);
      int? allowedTileIndex;

      if (!isHost) {
        final participant = await Participant.db.findFirstRow(
          session,
          where: (t) =>
              t.roomId.equals(room.id!) & t.token.equals(cleanedToken),
        );
        if (participant == null ||
            !RoomUtils.constantTimeEquals(participant.token, cleanedToken)) {
          throw RoomException(
            code: RoomErrorCode.unauthorized,
            message: 'Session is invalid.',
          );
        }
        if (!isEnded) {
          if (participant.tileIndex == null) {
            throw RoomException(
              code: RoomErrorCode.spectatorCannotDraw,
              message: 'Spectators do not have a drawable tile.',
            );
          }
          allowedTileIndex = participant.tileIndex!;
        }
      }

      final saved = await Stroke.db.find(
        session,
        where: (t) => allowedTileIndex == null
            ? t.roomId.equals(room.id!)
            : t.roomId.equals(room.id!) & t.tileIndex.equals(allowedTileIndex),
        orderBy: (t) => t.id.asc(),
      );

      final seenIds = <int>{};
      for (final stroke in saved) {
        final publicStroke = _toPublicStroke(stroke);
        if (seenIds.add(publicStroke.id)) {
          yield DrawingEvent(
            type: DrawingEventType.stroke,
            stroke: publicStroke,
          );
        }
      }

      await for (final incoming in updates.stream) {
        if (incoming.type == DrawingEventType.stroke) {
          final stroke = incoming.stroke;
          if (stroke == null) continue;
          if (allowedTileIndex != null &&
              stroke.tileIndex != allowedTileIndex) {
            continue;
          }
          if (!seenIds.add(stroke.id)) continue;
          yield incoming;
        } else if (incoming.type == DrawingEventType.tileCleared) {
          final clearedIndex = incoming.clearedTileIndex;
          if (clearedIndex == null) continue;
          if (allowedTileIndex != null && clearedIndex != allowedTileIndex) {
            continue;
          }
          yield incoming;
        } else if (incoming.type == DrawingEventType.gestureUndone) {
          final undoneTileIndex = incoming.undoneTileIndex;
          final undoneGestureId = incoming.undoneGestureId;
          if (undoneTileIndex == null || undoneGestureId == null) continue;
          if (allowedTileIndex != null && undoneTileIndex != allowedTileIndex) {
            continue;
          }
          yield incoming;
        }
      }
    } finally {
      session.messages.removeListener(channel, onEvent);
      if (!updates.isClosed) {
        unawaited(updates.close());
      }
    }
  }

  /// Sends one ephemeral live emoji reaction on the Reveal screen.
  ///
  /// Verifies the caller's token (host, player, or spectator), confirms the
  /// room has ended, enforces the strict 7-emoji allowlist, and rate-limits
  /// each person to ~2 reactions per second. Never writes to PostgreSQL.
  Future<void> sendReaction(
    Session session,
    String code,
    String token,
    String emoji,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = token.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Session is invalid.',
      );
    }

    if (!RevealHub.isAllowedEmoji(emoji)) {
      throw RoomException(
        code: RoomErrorCode.invalidReaction,
        message: 'That emoji reaction is not allowed.',
      );
    }

    final rawRoom = await Room.db.findFirstRow(
      session,
      where: (t) => t.joinCode.equals(normalizedCode),
    );
    if (rawRoom == null) {
      throw RoomException(
        code: RoomErrorCode.roomNotFound,
        message: 'Room "$normalizedCode" was not found.',
      );
    }

    final room = await _autoFinishIfExpired(session, rawRoom);
    if (room.state != RoomState.ended) {
      throw RoomException(
        code: RoomErrorCode.roomNotEnded,
        message: 'Reactions are only available after the round ends.',
      );
    }

    final String senderId;
    if (RoomUtils.constantTimeEquals(room.hostToken, cleanedToken)) {
      senderId = 'host';
    } else {
      final participant = await Participant.db.findFirstRow(
        session,
        where: (t) => t.roomId.equals(room.id!) & t.token.equals(cleanedToken),
      );
      if (participant == null ||
          !RoomUtils.constantTimeEquals(participant.token, cleanedToken)) {
        throw RoomException(
          code: RoomErrorCode.unauthorized,
          message: 'Session is invalid.',
        );
      }
      senderId = 'p:${participant.id}';
    }

    final rateKey = '$normalizedCode:$senderId';
    if (!RevealHub.allowReaction(rateKey)) {
      throw RoomException(
        code: RoomErrorCode.rateLimited,
        message: 'Slow down a little before reacting again.',
      );
    }

    await session.messages.postMessage(
      RevealHub.revealChannel(normalizedCode),
      RevealEvent(
        type: RevealEventType.reaction,
        emoji: emoji,
        reactionId: RevealHub.nextReactionId(),
      ),
    );
  }

  /// Sets (or clears with `null`) the host's spotlighted tile on the Reveal
  /// screen, broadcasting to every player and spectator in the room.
  Future<void> spotlightTile(
    Session session,
    String code,
    String hostToken,
    int? tileIndex,
  ) async {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = hostToken.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Only the host can spotlight a tile.',
      );
    }

    final rawRoom = await Room.db.findFirstRow(
      session,
      where: (t) => t.joinCode.equals(normalizedCode),
    );
    if (rawRoom == null) {
      throw RoomException(
        code: RoomErrorCode.roomNotFound,
        message: 'Room "$normalizedCode" was not found.',
      );
    }

    final room = await _autoFinishIfExpired(session, rawRoom);
    if (!RoomUtils.constantTimeEquals(room.hostToken, cleanedToken)) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Only the host can spotlight a tile.',
      );
    }

    if (room.state != RoomState.ended) {
      throw RoomException(
        code: RoomErrorCode.roomNotEnded,
        message: 'Tile spotlight is only available after the round ends.',
      );
    }

    if (tileIndex != null) {
      final totalTiles = (room.rows ?? 0) * (room.cols ?? 0);
      if (tileIndex < 0 || tileIndex >= totalTiles) {
        throw RoomException(
          code: RoomErrorCode.invalidTile,
          message: 'Invalid tile index.',
        );
      }
    }

    RevealHub.setSpotlight(normalizedCode, tileIndex);

    await session.messages.postMessage(
      RevealHub.revealChannel(normalizedCode),
      RevealEvent(
        type: RevealEventType.spotlight,
        tileIndex: tileIndex,
      ),
    );
  }

  /// Streams Reveal-only state: first a `snapshot` with token-free artist names
  /// and the host's currently highlighted tile, then live emoji `reaction`
  /// and host `spotlight` events without missing events.
  Stream<RevealEvent> watchReveal(
    Session session,
    String code,
    String token,
  ) async* {
    final normalizedCode = RoomUtils.normalizeJoinCode(code);
    if (!RoomUtils.isValidJoinCode(normalizedCode)) {
      throw RoomException(
        code: RoomErrorCode.invalidCode,
        message: 'Enter a valid 6-character room code.',
      );
    }

    final cleanedToken = token.trim();
    if (cleanedToken.isEmpty) {
      throw RoomException(
        code: RoomErrorCode.unauthorized,
        message: 'Session is invalid.',
      );
    }

    final channel = RevealHub.revealChannel(normalizedCode);
    final updates = StreamController<RevealEvent>();
    void onEvent(SerializableModel message) {
      if (message is RevealEvent && !updates.isClosed) {
        updates.add(message);
      }
    }

    session.messages.addListener(channel, onEvent);
    try {
      final rawRoom = await Room.db.findFirstRow(
        session,
        where: (t) => t.joinCode.equals(normalizedCode),
      );
      if (rawRoom == null) {
        throw RoomException(
          code: RoomErrorCode.roomNotFound,
          message: 'Room "$normalizedCode" was not found.',
        );
      }

      final room = await _autoFinishIfExpired(session, rawRoom);
      final isHost = RoomUtils.constantTimeEquals(room.hostToken, cleanedToken);
      if (!isHost) {
        final participant = await Participant.db.findFirstRow(
          session,
          where: (t) =>
              t.roomId.equals(room.id!) & t.token.equals(cleanedToken),
        );
        if (participant == null ||
            !RoomUtils.constantTimeEquals(participant.token, cleanedToken)) {
          throw RoomException(
            code: RoomErrorCode.unauthorized,
            message: 'Session is invalid.',
          );
        }
      }

      if (room.state != RoomState.ended) {
        throw RoomException(
          code: RoomErrorCode.roomNotEnded,
          message: 'Reveal details are only available after the round ends.',
        );
      }

      final participants = await Participant.db.find(
        session,
        where: (t) => t.roomId.equals(room.id!),
        orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
      );
      final artists = <RevealArtist>[
        for (final p in participants)
          if (p.tileIndex != null)
            RevealArtist(tileIndex: p.tileIndex!, nickname: p.nickname),
      ];

      yield RevealEvent(
        type: RevealEventType.snapshot,
        tileIndex: RevealHub.getSpotlight(normalizedCode),
        artists: artists,
      );

      await for (final incoming in updates.stream) {
        yield incoming;
      }
    } finally {
      session.messages.removeListener(channel, onEvent);
      if (!updates.isClosed) {
        unawaited(updates.close());
      }
    }
  }

  /// Lazily transitions a live room to `ended` once `now > endsAt + 1s`.
  Future<Room> _autoFinishIfExpired(Session session, Room room) async {
    final now = DateTime.now().toUtc();
    if (!_isExpired(room, now)) return room;

    RoomSnapshot? broadcast;
    final updated = await session.db.transaction((tx) async {
      final locked = await Room.db.findFirstRow(
        session,
        where: (t) => t.id.equals(room.id!),
        lockMode: LockMode.forUpdate,
        transaction: tx,
      );
      if (locked == null || !_isExpired(locked, now)) {
        return locked ?? room;
      }
      final finished = await Room.db.updateRow(
        session,
        locked.copyWith(state: RoomState.ended, endedAt: now),
        transaction: tx,
      );
      final participants = await Participant.db.find(
        session,
        where: (t) => t.roomId.equals(finished.id!),
        orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
        transaction: tx,
      );
      broadcast = _buildSnapshot(finished, participants, now);
      return finished;
    });

    if (broadcast != null) {
      await session.messages.postMessage(
        RoomUtils.roomChannel(room.joinCode),
        broadcast!,
      );
    }

    return updated;
  }

  static bool _isExpired(Room room, DateTime now) {
    final endsAt = room.endsAt;
    if (room.state != RoomState.live || endsAt == null) return false;
    return now.isAfter(endsAt.add(RoomImages.strokeGracePeriod));
  }

  Future<RoomSnapshot?> _fetchSnapshot(
    Session session,
    String normalizedCode,
  ) async {
    final room = await Room.db.findFirstRow(
      session,
      where: (t) => t.joinCode.equals(normalizedCode),
    );
    if (room == null) return null;

    final effectiveRoom = await _autoFinishIfExpired(session, room);

    final participants = await Participant.db.find(
      session,
      where: (t) => t.roomId.equals(effectiveRoom.id!),
      orderByList: (t) => [t.joinedAt.asc(), t.id.asc()],
    );

    return _buildSnapshot(effectiveRoom, participants, DateTime.now().toUtc());
  }

  static PublicStroke _toPublicStroke(Stroke stroke) => PublicStroke(
    id: stroke.id!,
    tileIndex: stroke.tileIndex,
    gestureId: stroke.gestureId,
    clientStrokeId: stroke.clientStrokeId,
    color: stroke.color,
    width: stroke.width,
    points: stroke.points,
    fillData: stroke.fillData,
    createdAt: stroke.createdAt,
  );

  static RoomSnapshot _buildSnapshot(
    Room room,
    List<Participant> participants,
    DateTime serverNow,
  ) {
    final players = participants.map(_toLobbyPlayer).toList();
    return RoomSnapshot(
      joinCode: room.joinCode,
      state: room.state,
      players: players,
      playerCount: players.length,
      imageKey: room.imageKey,
      rows: room.rows,
      cols: room.cols,
      startedAt: room.startedAt,
      durationSeconds: room.durationSeconds,
      endsAt: room.endsAt,
      endedAt: room.endedAt,
      serverNow: serverNow,
    );
  }

  static LobbyPlayer _toLobbyPlayer(Participant participant) => LobbyPlayer(
    id: participant.id!,
    nickname: participant.nickname,
    joinedAt: participant.joinedAt,
    tileIndex: participant.tileIndex,
  );

  static String _snapshotSignature(RoomSnapshot snapshot) {
    final playerPairs = snapshot.players
        .map((p) => '${p.id}:${p.tileIndex ?? -1}')
        .join(',');
    return '${snapshot.state.name}|${snapshot.imageKey ?? ''}|'
        '${snapshot.rows ?? 0}x${snapshot.cols ?? 0}|'
        '${snapshot.endsAt?.millisecondsSinceEpoch ?? 0}|'
        '${snapshot.endedAt?.millisecondsSinceEpoch ?? 0}|$playerPairs';
  }

  static int _maxPlayerId(RoomSnapshot snapshot) {
    var maxId = 0;
    for (final player in snapshot.players) {
      if (player.id > maxId) {
        maxId = player.id;
      }
    }
    return maxId;
  }
}
