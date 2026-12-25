import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../client.dart' as app_client;
import '../config/app_config.dart';
import '../config/round_timer.dart';
import '../widgets/mosaic_surface.dart';

/// Provides loaded runtime configuration (API URL + QR join base URL).
final appConfigProvider = Provider<AppConfig>((ref) => app_client.appConfig);

/// Provides the initialized Serverpod RPC client.
final serverClientProvider = Provider<Client>((ref) => app_client.client);

/// Holds live lobby stream state including reconnect status, preserved data,
/// and the latest server-to-local clock offset.
class LobbyState {
  final String joinCode;
  final LobbyStatusKind status;
  final RoomSnapshot? snapshot;
  final Duration serverOffset;
  final String? errorMessage;
  final int reconnectAttempt;
  final bool isFatalError;

  const LobbyState({
    required this.joinCode,
    this.status = LobbyStatusKind.connecting,
    this.snapshot,
    this.serverOffset = Duration.zero,
    this.errorMessage,
    this.reconnectAttempt = 0,
    this.isFatalError = false,
  });

  List<LobbyPlayer> get players => snapshot?.players ?? const [];
  int get playerCount => snapshot?.playerCount ?? 0;

  LobbyState copyWith({
    LobbyStatusKind? status,
    RoomSnapshot? snapshot,
    Duration? serverOffset,
    String? errorMessage,
    bool clearError = false,
    int? reconnectAttempt,
    bool? isFatalError,
  }) {
    return LobbyState(
      joinCode: joinCode,
      status: status ?? this.status,
      snapshot: snapshot ?? this.snapshot,
      serverOffset: serverOffset ?? this.serverOffset,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      reconnectAttempt: reconnectAttempt ?? this.reconnectAttempt,
      isFatalError: isFatalError ?? this.isFatalError,
    );
  }
}

/// Manages a live `watchRoom` stream with exponential-backoff reconnection.
final lobbyProvider = NotifierProvider.autoDispose
    .family<LobbyNotifier, LobbyState, String>(LobbyNotifier.new);

class LobbyNotifier extends Notifier<LobbyState> {
  LobbyNotifier(this.joinCode);

  final String joinCode;

  StreamSubscription<RoomSnapshot>? _subscription;
  Timer? _reconnectTimer;
  bool _disposed = false;

  @override
  LobbyState build() {
    _disposed = false;
    ref.onDispose(_cleanup);

    Future.microtask(_connect);
    return LobbyState(joinCode: joinCode);
  }

  /// Manually retries the stream immediately (resetting backoff).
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
      status: state.snapshot == null
          ? LobbyStatusKind.connecting
          : LobbyStatusKind.reconnecting,
      isFatalError: false,
    );

    final stream = ref.read(serverClientProvider).room.watchRoom(joinCode);
    _subscription = stream.listen(
      (snapshot) {
        if (_disposed) return;
        state = state.copyWith(
          status: LobbyStatusKind.live,
          snapshot: snapshot,
          serverOffset: RoundTimer.computeServerOffset(
            serverNow: snapshot.serverNow,
          ),
          clearError: true,
          reconnectAttempt: 0,
          isFatalError: false,
        );
      },
      onError: (Object error) {
        if (_disposed) return;
        if (error is RoomException &&
            (error.code == RoomErrorCode.roomNotFound ||
                error.code == RoomErrorCode.invalidCode)) {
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
        _scheduleReconnect('Connection to lobby closed. Reconnecting…');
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

/// Converts RPC/network errors into short, player-friendly messages.
String friendlyRoomError(Object error) {
  if (error is RoomException) return error.message;
  final raw = error.toString();
  if (raw.contains('SocketException') ||
      raw.contains('Failed host lookup') ||
      raw.contains('Connection refused') ||
      raw.contains('XMLHttpRequest')) {
    return 'Could not reach the Mosaic server. Check your connection and try again.';
  }
  return 'Something went wrong talking to the server. Please try again.';
}
