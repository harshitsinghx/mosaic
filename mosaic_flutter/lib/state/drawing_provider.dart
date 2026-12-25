import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../widgets/mosaic_surface.dart';
import '../widgets/stroke_canvas.dart';
import 'room_providers.dart';

/// Auth parameters identifying a live `watchStrokes` subscription.
typedef DrawingStreamKey = ({String joinCode, String token});

/// Holds confirmed strokes grouped by `tileIndex` plus stream health state.
class DrawingState {
  final LobbyStatusKind status;
  final Map<int, List<RenderStroke>> strokesByTile;
  final String? errorMessage;
  final int reconnectAttempt;
  final bool isFatalError;

  const DrawingState({
    this.status = LobbyStatusKind.connecting,
    this.strokesByTile = const {},
    this.errorMessage,
    this.reconnectAttempt = 0,
    this.isFatalError = false,
  });

  List<RenderStroke> strokesForTile(int tileIndex) =>
      strokesByTile[tileIndex] ?? const [];

  DrawingState copyWith({
    LobbyStatusKind? status,
    Map<int, List<RenderStroke>>? strokesByTile,
    String? errorMessage,
    bool clearError = false,
    int? reconnectAttempt,
    bool? isFatalError,
  }) {
    return DrawingState(
      status: status ?? this.status,
      strokesByTile: strokesByTile ?? this.strokesByTile,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      reconnectAttempt: reconnectAttempt ?? this.reconnectAttempt,
      isFatalError: isFatalError ?? this.isFatalError,
    );
  }
}

/// Manages a live `watchStrokes` stream with exponential-backoff reconnection
/// and stroke deduplication so host and player canvases stay perfectly synced.
final drawingProvider = NotifierProvider.autoDispose
    .family<DrawingNotifier, DrawingState, DrawingStreamKey>(
      DrawingNotifier.new,
    );

class DrawingNotifier extends Notifier<DrawingState> {
  DrawingNotifier(this.streamKey);

  final DrawingStreamKey streamKey;

  StreamSubscription<PublicStroke>? _subscription;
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

  /// Adds a confirmed stroke immediately (e.g. from `addStroke` return) without
  /// waiting for the echo over the stream. Duplicates are ignored safely.
  void recordStroke(PublicStroke stroke) {
    final key = '${stroke.tileIndex}:${stroke.clientStrokeId}';
    if (!_seenKeys.add(key)) return;

    final nextMap = Map<int, List<RenderStroke>>.from(state.strokesByTile);
    final list = List<RenderStroke>.from(nextMap[stroke.tileIndex] ?? const []);
    list.add(RenderStroke.fromPublic(stroke));
    nextMap[stroke.tileIndex] = list;

    state = state.copyWith(strokesByTile: nextMap);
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
        .watchStrokes(streamKey.joinCode, streamKey.token);

    _subscription = stream.listen(
      (stroke) {
        if (_disposed) return;
        state = state.copyWith(
          status: LobbyStatusKind.live,
          clearError: true,
          reconnectAttempt: 0,
          isFatalError: false,
        );
        recordStroke(stroke);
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
