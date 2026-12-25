import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../config/round_timer.dart';
import '../widgets/mosaic_surface.dart';
import 'room_providers.dart';

/// Manages live drawing events (`stroke` and `tileCleared`) grouped by tile,
/// with deduplication and exponential-backoff reconnection.
typedef DrawingStreamKey = ({String joinCode, String token});

class DrawingState {
  final LobbyStatusKind status;
  final Map<int, List<PublicStroke>> strokesByTile;
  final Map<int, int> clearVersions;
  final String? errorMessage;
  final int reconnectAttempt;
  final bool isFatalError;

  const DrawingState({
    this.status = LobbyStatusKind.connecting,
    this.strokesByTile = const {},
    this.clearVersions = const {},
    this.errorMessage,
    this.reconnectAttempt = 0,
    this.isFatalError = false,
  });

  List<PublicStroke> strokesForTile(int tileIndex) =>
      strokesByTile[tileIndex] ?? const [];

  int clearVersionForTile(int tileIndex) => clearVersions[tileIndex] ?? 0;

  DrawingState copyWith({
    LobbyStatusKind? status,
    Map<int, List<PublicStroke>>? strokesByTile,
    Map<int, int>? clearVersions,
    String? errorMessage,
    bool clearError = false,
    int? reconnectAttempt,
    bool? isFatalError,
  }) {
    return DrawingState(
      status: status ?? this.status,
      strokesByTile: strokesByTile ?? this.strokesByTile,
      clearVersions: clearVersions ?? this.clearVersions,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      reconnectAttempt: reconnectAttempt ?? this.reconnectAttempt,
      isFatalError: isFatalError ?? this.isFatalError,
    );
  }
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

  /// Adds a confirmed stroke immediately without waiting for the stream echo.
  void recordStroke(PublicStroke stroke) {
    final key = '${stroke.tileIndex}:${stroke.clientStrokeId}';
    if (!_seenKeys.add(key)) return;

    final nextMap = Map<int, List<PublicStroke>>.from(state.strokesByTile);
    final list = List<PublicStroke>.from(nextMap[stroke.tileIndex] ?? const []);
    list.add(stroke);
    nextMap[stroke.tileIndex] = list;

    state = state.copyWith(strokesByTile: nextMap);
  }

  /// Clears all strokes for [tileIndex] when host clears a tile or removes a player.
  void clearTile(int tileIndex) {
    _seenKeys.removeWhere((k) => k.startsWith('$tileIndex:'));
    final nextMap = Map<int, List<PublicStroke>>.from(state.strokesByTile)
      ..remove(tileIndex);
    final nextVersions = Map<int, int>.from(state.clearVersions);
    nextVersions[tileIndex] = (nextVersions[tileIndex] ?? 0) + 1;

    state = state.copyWith(
      strokesByTile: nextMap,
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
