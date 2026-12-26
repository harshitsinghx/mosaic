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
/// - incremental per-tile `List<RenderStroke>` updates + `cacheEpoch` tracking
///   so `TileStrokeLayerCache` paints only new segments in O(Δ) time,
/// - frame-rate (~16 ms / 60 Hz) event coalescing for incoming WebSocket events,
/// - undone-gesture suppression, and
/// - exponential-backoff reconnection.
typedef DrawingStreamKey = ({String joinCode, String token});

class DrawingState {
  final LobbyStatusKind status;
  final Map<int, List<PublicStroke>> strokesByTile;
  final Map<int, List<RenderStroke>> renderStrokesByTile;
  final Map<int, int> cacheEpochs;
  final Map<int, int> clearVersions;
  final Map<int, Set<String>> undoneGesturesByTile;
  final String? errorMessage;
  final int reconnectAttempt;
  final bool isFatalError;

  const DrawingState({
    this.status = LobbyStatusKind.connecting,
    this.strokesByTile = const {},
    this.renderStrokesByTile = const {},
    this.cacheEpochs = const {},
    this.clearVersions = const {},
    this.undoneGesturesByTile = const {},
    this.errorMessage,
    this.reconnectAttempt = 0,
    this.isFatalError = false,
  });

  List<PublicStroke> strokesForTile(int tileIndex) =>
      strokesByTile[tileIndex] ?? const [];

  /// Returns a stable cached list reference for [tileIndex]; unchanged tiles
  /// keep the exact same instance so unchanged tile widgets skip rebuilds.
  List<RenderStroke> renderStrokesForTile(int tileIndex) =>
      renderStrokesByTile[tileIndex] ?? const [];

  /// Incremented only on undo, clear, or out-of-order insert so the tile's
  /// offscreen bitmap cache knows when to rebuild instead of appending.
  int cacheEpochForTile(int tileIndex) => cacheEpochs[tileIndex] ?? 0;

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
    Map<int, int>? cacheEpochs,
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
      cacheEpochs: cacheEpochs ?? this.cacheEpochs,
      clearVersions: clearVersions ?? this.clearVersions,
      undoneGesturesByTile: undoneGesturesByTile ?? this.undoneGesturesByTile,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      reconnectAttempt: reconnectAttempt ?? this.reconnectAttempt,
      isFatalError: isFatalError ?? this.isFatalError,
    );
  }
}

/// Inserts [incoming] into [list] in deterministic order and returns the index
/// where it was inserted:
/// - If [list] already has segments with the same `gestureId`, inserts by
///   numeric segment suffix (`<gestureId>_<index>`) so out-of-order pipelined
///   segments still render in exact drawing order (`0, 1, 2, ...`).
/// - Otherwise appends at the end.
int insertStrokeOrdered(List<PublicStroke> list, PublicStroke incoming) {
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
      return insertAt;
    }
  }
  final insertAt = list.length;
  list.add(incoming);
  return insertAt;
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

  static const Duration _frameFlushInterval = Duration(milliseconds: 16);

  final DrawingStreamKey streamKey;

  StreamSubscription<DrawingEvent>? _subscription;
  Timer? _reconnectTimer;
  Timer? _flushTimer;
  final List<DrawingEvent> _pendingEvents = [];
  final Set<String> _seenKeys = {};
  bool _disposed = false;

  @override
  DrawingState build() {
    _disposed = false;
    _seenKeys.clear();
    _pendingEvents.clear();
    ref.onDispose(_cleanup);
    Future.microtask(_connect);
    return const DrawingState();
  }

  /// Adds a confirmed stroke immediately unless its gesture was already undone.
  /// Updates only the changed tile's cached `List<RenderStroke>` incrementally.
  void recordStroke(PublicStroke stroke) {
    final working = _WorkingBatch(state, _seenKeys);
    if (!working.applyStroke(stroke)) return;
    state = working.commit();
  }

  /// Removes all segments of [gestureId] on [tileIndex] and remembers the
  /// tombstone so late-arriving segments never reappear.
  void undoGesture(int tileIndex, String gestureId) {
    final working = _WorkingBatch(state, _seenKeys);
    working.applyUndo(tileIndex, gestureId);
    state = working.commit();
  }

  /// Clears all strokes for [tileIndex] when host clears a tile or removes a player.
  void clearTile(int tileIndex) {
    final working = _WorkingBatch(state, _seenKeys);
    working.applyClear(tileIndex);
    state = working.commit();
  }

  void _flushPendingEvents() {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (_disposed || _pendingEvents.isEmpty) return;

    final events = List<DrawingEvent>.from(_pendingEvents);
    _pendingEvents.clear();

    final working = _WorkingBatch(state, _seenKeys);
    var changed = false;
    for (final event in events) {
      if (event.type == DrawingEventType.stroke && event.stroke != null) {
        if (working.applyStroke(event.stroke!)) changed = true;
      } else if (event.type == DrawingEventType.tileCleared &&
          event.clearedTileIndex != null) {
        working.applyClear(event.clearedTileIndex!);
        changed = true;
      } else if (event.type == DrawingEventType.gestureUndone &&
          event.undoneTileIndex != null &&
          event.undoneGestureId != null) {
        working.applyUndo(event.undoneTileIndex!, event.undoneGestureId!);
        changed = true;
      }
    }

    final needsStatusUpdate = state.status != LobbyStatusKind.live;
    if (changed || needsStatusUpdate) {
      state = working.commit(
        status: LobbyStatusKind.live,
        clearError: true,
        reconnectAttempt: 0,
        isFatalError: false,
      );
    }
  }

  void retry() {
    if (_disposed) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _flushTimer?.cancel();
    _flushTimer = null;
    _pendingEvents.clear();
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

    final nextStatus = _seenKeys.isEmpty
        ? LobbyStatusKind.connecting
        : LobbyStatusKind.reconnecting;
    if (state.status != nextStatus || state.isFatalError) {
      state = state.copyWith(
        status: nextStatus,
        isFatalError: false,
      );
    }

    final stream = ref
        .read(serverClientProvider)
        .room
        .watchDrawing(streamKey.joinCode, streamKey.token);

    _subscription = stream.listen(
      (event) {
        if (_disposed) return;
        _pendingEvents.add(event);
        _flushTimer ??= Timer(_frameFlushInterval, _flushPendingEvents);
      },
      onError: (Object error) {
        if (_disposed) return;
        _flushPendingEvents();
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
        _flushPendingEvents();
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
    _flushTimer?.cancel();
    _flushTimer = null;
    _pendingEvents.clear();
    unawaited(_subscription?.cancel());
    _subscription = null;
  }
}

/// Applies one or more drawing events lazily, copying each touched tile's
/// lists at most once per 16 ms frame flush and allocating only the new
/// `RenderStroke` objects on append-only strokes.
class _WorkingBatch {
  _WorkingBatch(this._base, this._seenKeys);

  final DrawingState _base;
  final Set<String> _seenKeys;

  Map<int, List<PublicStroke>>? _strokesByTile;
  Map<int, List<RenderStroke>>? _renderByTile;
  Map<int, int>? _cacheEpochs;
  Map<int, int>? _clearVersions;
  Map<int, Set<String>>? _undoneByTile;
  final Set<int> _copiedStrokeTiles = {};
  final Set<int> _copiedRenderTiles = {};
  final Set<int> _copiedUndoneTiles = {};

  Map<int, List<PublicStroke>> get _strokes =>
      _strokesByTile ??= Map<int, List<PublicStroke>>.from(_base.strokesByTile);
  Map<int, List<RenderStroke>> get _renders => _renderByTile ??=
      Map<int, List<RenderStroke>>.from(_base.renderStrokesByTile);
  Map<int, int> get _epochs =>
      _cacheEpochs ??= Map<int, int>.from(_base.cacheEpochs);
  Map<int, int> get _clears =>
      _clearVersions ??= Map<int, int>.from(_base.clearVersions);
  Map<int, Set<String>> get _undone =>
      _undoneByTile ??= Map<int, Set<String>>.from(_base.undoneGesturesByTile);

  bool _isUndone(int tileIndex, String gestureId) {
    final map = _undoneByTile ?? _base.undoneGesturesByTile;
    return map[tileIndex]?.contains(gestureId) ?? false;
  }

  bool applyStroke(PublicStroke stroke) {
    final tileIndex = stroke.tileIndex;
    if (_isUndone(tileIndex, stroke.gestureId)) return false;

    final key = '$tileIndex:${stroke.clientStrokeId}';
    if (!_seenKeys.add(key)) return false;

    final strokesMap = _strokes;
    final rendersMap = _renders;

    List<PublicStroke> publicList;
    if (_copiedStrokeTiles.add(tileIndex)) {
      publicList = List<PublicStroke>.from(strokesMap[tileIndex] ?? const []);
      strokesMap[tileIndex] = publicList;
    } else {
      publicList = strokesMap[tileIndex]!;
    }

    List<RenderStroke> renderList;
    if (_copiedRenderTiles.add(tileIndex)) {
      renderList = List<RenderStroke>.from(rendersMap[tileIndex] ?? const []);
      rendersMap[tileIndex] = renderList;
    } else {
      renderList = rendersMap[tileIndex]!;
    }

    final previousLen = publicList.length;
    final insertAt = insertStrokeOrdered(publicList, stroke);
    final renderStroke = RenderStroke.fromPublic(stroke);
    if (insertAt == previousLen) {
      // Append-only fast path: O(1), cacheEpoch stays unchanged!
      renderList.add(renderStroke);
    } else {
      // Out-of-order insert: invalidate offscreen tile cache so it rebuilds.
      renderList.insert(insertAt, renderStroke);
      final epochs = _epochs;
      epochs[tileIndex] = (epochs[tileIndex] ?? 0) + 1;
    }
    return true;
  }

  void applyUndo(int tileIndex, String gestureId) {
    final undoneMap = _undone;
    Set<String> tileSet;
    if (_copiedUndoneTiles.add(tileIndex)) {
      tileSet = Set<String>.from(undoneMap[tileIndex] ?? const {});
      undoneMap[tileIndex] = tileSet;
    } else {
      tileSet = undoneMap[tileIndex]!;
    }
    tileSet.add(gestureId);

    final strokesMap = _strokes;
    final existing = strokesMap[tileIndex];
    if (existing != null) {
      final filtered = existing.where((s) => s.gestureId != gestureId).toList();
      for (final removed in existing) {
        if (removed.gestureId == gestureId) {
          _seenKeys.remove('$tileIndex:${removed.clientStrokeId}');
        }
      }
      strokesMap[tileIndex] = filtered;
      _copiedStrokeTiles.add(tileIndex);

      _renders[tileIndex] = filtered
          .map(RenderStroke.fromPublic)
          .toList(growable: true);
      _copiedRenderTiles.add(tileIndex);
    }

    final epochs = _epochs;
    epochs[tileIndex] = (epochs[tileIndex] ?? 0) + 1;
  }

  void applyClear(int tileIndex) {
    _seenKeys.removeWhere((k) => k.startsWith('$tileIndex:'));
    _strokes.remove(tileIndex);
    _renders.remove(tileIndex);
    _copiedStrokeTiles.remove(tileIndex);
    _copiedRenderTiles.remove(tileIndex);
    final epochs = _epochs;
    epochs[tileIndex] = (epochs[tileIndex] ?? 0) + 1;
    final clears = _clears;
    clears[tileIndex] = (clears[tileIndex] ?? 0) + 1;
  }

  DrawingState commit({
    LobbyStatusKind? status,
    bool clearError = false,
    int? reconnectAttempt,
    bool? isFatalError,
  }) {
    return _base.copyWith(
      status: status,
      strokesByTile: _strokesByTile,
      renderStrokesByTile: _renderByTile,
      cacheEpochs: _cacheEpochs,
      clearVersions: _clearVersions,
      undoneGesturesByTile: _undoneByTile,
      clearError: clearError,
      reconnectAttempt: reconnectAttempt,
      isFatalError: isFatalError,
    );
  }
}

/// Converts a server-skew-corrected countdown into a crisp pill color helper.
bool isUrgentTime(Duration remaining) =>
    remaining.inSeconds <= 10 && remaining > Duration.zero;

/// Convenience helper for updating clock offset when a snapshot arrives.
Duration serverOffsetFromSnapshot(RoomSnapshot snapshot) =>
    RoundTimer.computeServerOffset(serverNow: snapshot.serverNow);
