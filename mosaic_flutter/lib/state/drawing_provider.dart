import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../config/round_timer.dart';
import '../widgets/mosaic_surface.dart';
import '../widgets/stroke_canvas.dart';
import 'room_providers.dart';

/// Manages live drawing events (`stroke`, `tileCleared`, and `gestureUndone`)
/// grouped by tile, with:
/// - deduplication,
/// - deterministic segment ordering for pipelined/out-of-order arrivals,
/// - cached per-tile `List<RenderStroke>` references for selective repainting,
/// - undone-gesture suppression, and
/// - exponential-backoff reconnection.
typedef DrawingStreamKey = ({String joinCode, String token});

class DrawingState {
  final LobbyStatusKind status;
  final Map<int, List<PublicStroke>> strokesByTile;
  final Map<int, List<RenderStroke>> renderStrokesByTile;
  final Map<int, int> clearVersions;
  final Map<int, Set<String>> undoneGesturesByTile;
  final String? errorMessage;
  final int reconnectAttempt;
  final bool isFatalError;

  const DrawingState({
    this.status = LobbyStatusKind.connecting,
    this.strokesByTile = const {},
    this.renderStrokesByTile = const {},
    this.clearVersions = const {},
    this.undoneGesturesByTile = const {},
    this.errorMessage,
    this.reconnectAttempt = 0,
    this.isFatalError = false,
  });

  List<PublicStroke> strokesForTile(int tileIndex) =>
      strokesByTile[tileIndex] ?? const [];

  /// Returns a stable cached list reference for [tileIndex]; unchanged tiles
  /// keep the exact same instance so `TileStrokePainter.shouldRepaint` skips them.
  List<RenderStroke> renderStrokesForTile(int tileIndex) =>
      renderStrokesByTile[tileIndex] ?? const [];

  int clearVersionForTile(int tileIndex) => clearVersions[tileIndex] ?? 0;

  bool isGestureUndone(int tileIndex, String gestureId) =>
      undoneGesturesByTile[tileIndex]?.contains(gestureId) ?? false;

  /// Returns the latest non-undone `gestureId` on [tileIndex], or `null` when
  /// the tile has no strokes to undo.
  String? lastGestureIdForTile(int tileIndex) {
    final list = strokesByTile[tileIndex];
    if (list == null || list.isEmpty) return null;
    for (var i = list.length - 1; i >= 0; i--) {
      final gid = list[i].gestureId;
      if (!isGestureUndone(tileIndex, gid)) {
        return gid;
      }
    }
    return null;
  }

  DrawingState copyWith({
    LobbyStatusKind? status,
    Map<int, List<PublicStroke>>? strokesByTile,
    Map<int, List<RenderStroke>>? renderStrokesByTile,
    Map<int, int>? clearVersions,
    Map<int, Set<String>>? undoneGesturesByTile,
    String? errorMessage,
    bool clearError = false,
    int? reconnectAttempt,
    bool? isFatalError,
  }) {
    return DrawingState(
      status: status ?? this.status,
      strokesByTile: strokesByTile ?? this.strokesByTile,
      renderStrokesByTile: renderStrokesByTile ?? this.renderStrokesByTile,
      clearVersions: clearVersions ?? this.clearVersions,
      undoneGesturesByTile: undoneGesturesByTile ?? this.undoneGesturesByTile,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      reconnectAttempt: reconnectAttempt ?? this.reconnectAttempt,
      isFatalError: isFatalError ?? this.isFatalError,
    );
  }
}

/// Inserts [incoming] into [list] in deterministic order:
/// - If [list] already has segments with the same `gestureId`, inserts by
///   numeric segment suffix (`<gestureId>_<index>`) so out-of-order pipelined
///   segments still render in exact drawing order (`0, 1, 2, ...`).
/// - Otherwise appends at the end.
void insertStrokeOrdered(List<PublicStroke> list, PublicStroke incoming) {
  final incomingSeg = _parseSegmentIndex(incoming.clientStrokeId);
  if (incomingSeg != null) {
    var insertAt = list.length;
    var foundSameGesture = false;
    for (var i = 0; i < list.length; i++) {
      final existing = list[i];
      if (existing.gestureId != incoming.gestureId) continue;
      foundSameGesture = true;
      final existingSeg = _parseSegmentIndex(existing.clientStrokeId);
      if (existingSeg != null && incomingSeg < existingSeg) {
        insertAt = i;
        break;
      }
      insertAt = i + 1;
    }
    if (foundSameGesture) {
      list.insert(insertAt, incoming);
      return;
    }
  }
  list.add(incoming);
}

int? _parseSegmentIndex(String clientStrokeId) {
  final idx = clientStrokeId.lastIndexOf('_');
  if (idx < 0 || idx + 1 >= clientStrokeId.length) return null;
  return int.tryParse(clientStrokeId.substring(idx + 1));
}

final drawingProvider = NotifierProvider.autoDispose
    .family<DrawingNotifier, DrawingState, DrawingStreamKey>(
      DrawingNotifier.new,
    );

class DrawingNotifier extends Notifier<DrawingState> {
  DrawingNotifier(this.streamKey);

  final DrawingStreamKey streamKey;

  StreamSubscription<DrawingEvent>? _subscription;
  Timer? _reconnectTimer;
  final Set<String> _seenKeys = {};
  bool _disposed = false;

  @override
  DrawingState build() {
    _disposed = false;
    _seenKeys.clear();
    ref.onDispose(_cleanup);
    Future.microtask(_connect);
    return const DrawingState();
  }

  /// Adds a confirmed stroke immediately unless its gesture was already undone.
  /// Only updates the changed tile's cached `List<RenderStroke>` reference.
  void recordStroke(PublicStroke stroke) {
    if (state.isGestureUndone(stroke.tileIndex, stroke.gestureId)) return;

    final key = '${stroke.tileIndex}:${stroke.clientStrokeId}';
    if (!_seenKeys.add(key)) return;

    final nextMap = Map<int, List<PublicStroke>>.from(state.strokesByTile);
    final list = List<PublicStroke>.from(nextMap[stroke.tileIndex] ?? const []);
    insertStrokeOrdered(list, stroke);
    nextMap[stroke.tileIndex] = list;

    final nextRenderMap = Map<int, List<RenderStroke>>.from(
      state.renderStrokesByTile,
    );
    nextRenderMap[stroke.tileIndex] = list
        .map(RenderStroke.fromPublic)
        .toList(growable: false);

    state = state.copyWith(
      strokesByTile: nextMap,
      renderStrokesByTile: nextRenderMap,
    );
  }

  /// Removes all segments of [gestureId] on [tileIndex] and remembers the
  /// tombstone so late-arriving segments never reappear.
  void undoGesture(int tileIndex, String gestureId) {
    final nextUndone = Map<int, Set<String>>.from(state.undoneGesturesByTile);
    final tileSet = Set<String>.from(nextUndone[tileIndex] ?? const {})
      ..add(gestureId);
    nextUndone[tileIndex] = tileSet;

    final nextMap = Map<int, List<PublicStroke>>.from(state.strokesByTile);
    final nextRenderMap = Map<int, List<RenderStroke>>.from(
      state.renderStrokesByTile,
    );
    final existing = nextMap[tileIndex];
    if (existing != null) {
      final filtered = existing.where((s) => s.gestureId != gestureId).toList();
      for (final removed in existing) {
        if (removed.gestureId == gestureId) {
          _seenKeys.remove('$tileIndex:${removed.clientStrokeId}');
        }
      }
      nextMap[tileIndex] = filtered;
      nextRenderMap[tileIndex] = filtered
          .map(RenderStroke.fromPublic)
          .toList(growable: false);
    }

    state = state.copyWith(
      strokesByTile: nextMap,
      renderStrokesByTile: nextRenderMap,
      undoneGesturesByTile: nextUndone,
    );
  }

  /// Clears all strokes for [tileIndex] when host clears a tile or removes a player.
  void clearTile(int tileIndex) {
    _seenKeys.removeWhere((k) => k.startsWith('$tileIndex:'));
    final nextMap = Map<int, List<PublicStroke>>.from(state.strokesByTile)
      ..remove(tileIndex);
    final nextRenderMap = Map<int, List<RenderStroke>>.from(
      state.renderStrokesByTile,
    )..remove(tileIndex);
    final nextVersions = Map<int, int>.from(state.clearVersions);
    nextVersions[tileIndex] = (nextVersions[tileIndex] ?? 0) + 1;

    state = state.copyWith(
      strokesByTile: nextMap,
      renderStrokesByTile: nextRenderMap,
      clearVersions: nextVersions,
    );
  }

  void retry() {
    if (_disposed) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    state = state.copyWith(
      reconnectAttempt: 0,
      isFatalError: false,
      clearError: true,
    );
    _connect();
  }

  void _connect() {
    if (_disposed) return;
    unawaited(_subscription?.cancel());

    state = state.copyWith(
      status: _seenKeys.isEmpty
          ? LobbyStatusKind.connecting
          : LobbyStatusKind.reconnecting,
      isFatalError: false,
    );

    final stream = ref
        .read(serverClientProvider)
        .room
        .watchDrawing(streamKey.joinCode, streamKey.token);

    _subscription = stream.listen(
      (event) {
        if (_disposed) return;
        state = state.copyWith(
          status: LobbyStatusKind.live,
          clearError: true,
          reconnectAttempt: 0,
          isFatalError: false,
        );
        if (event.type == DrawingEventType.stroke && event.stroke != null) {
          recordStroke(event.stroke!);
        } else if (event.type == DrawingEventType.tileCleared &&
            event.clearedTileIndex != null) {
          clearTile(event.clearedTileIndex!);
        } else if (event.type == DrawingEventType.gestureUndone &&
            event.undoneTileIndex != null &&
            event.undoneGestureId != null) {
          undoGesture(event.undoneTileIndex!, event.undoneGestureId!);
        }
      },
      onError: (Object error) {
        if (_disposed) return;
        if (error is RoomException &&
            (error.code == RoomErrorCode.unauthorized ||
                error.code == RoomErrorCode.roomNotFound ||
                error.code == RoomErrorCode.invalidCode ||
                error.code == RoomErrorCode.spectatorCannotDraw)) {
          state = state.copyWith(
            status: LobbyStatusKind.error,
            errorMessage: error.message,
            isFatalError: true,
          );
          return;
        }
        _scheduleReconnect(friendlyRoomError(error));
      },
      onDone: () {
        if (_disposed) return;
        _scheduleReconnect('Drawing connection closed. Reconnecting…');
      },
      cancelOnError: true,
    );
  }

  void _scheduleReconnect(String message) {
    if (_disposed) return;
    final nextAttempt = state.reconnectAttempt + 1;
    final delaySeconds = math.min(8, 1 << math.min(nextAttempt - 1, 3));

    state = state.copyWith(
      status: LobbyStatusKind.reconnecting,
      errorMessage: message,
      reconnectAttempt: nextAttempt,
    );

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), _connect);
  }

  void _cleanup() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
  }
}

/// Converts a server-skew-corrected countdown into a crisp pill color helper.
bool isUrgentTime(Duration remaining) =>
    remaining.inSeconds <= 10 && remaining > Duration.zero;

/// Convenience helper for updating clock offset when a snapshot arrives.
Duration serverOffsetFromSnapshot(RoomSnapshot snapshot) =>
    RoundTimer.computeServerOffset(serverNow: snapshot.serverNow);
