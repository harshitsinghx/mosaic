import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../widgets/mosaic_surface.dart';
import 'room_providers.dart';

/// Exact 7 allowed reaction emojis matching the server allowlist.
const List<String> revealAllowedEmojis = [
  '👏',
  '😂',
  '😍',
  '🔥',
  '🎉',
  '👍',
  '👎',
];

/// Caps simultaneous floating emoji animations so phones stay smooth.
const int maxConcurrentFloatingReactions = 20;

typedef RevealStreamKey = ({String joinCode, String token});

class FloatingReaction {
  final String id;
  final String emoji;
  final double xFraction;
  final double driftX;

  const FloatingReaction({
    required this.id,
    required this.emoji,
    required this.xFraction,
    required this.driftX,
  });
}

class RevealState {
  final LobbyStatusKind status;
  final Map<int, String> artistsByTile;
  final int? spotlightTileIndex;
  final List<FloatingReaction> reactions;
  final String? errorMessage;
  final int reconnectAttempt;

  const RevealState({
    this.status = LobbyStatusKind.connecting,
    this.artistsByTile = const {},
    this.spotlightTileIndex,
    this.reactions = const [],
    this.errorMessage,
    this.reconnectAttempt = 0,
  });

  /// Returns the artist nickname for [tileIndex], or `null` if the tile is empty.
  String? artistNameFor(int tileIndex) => artistsByTile[tileIndex];

  RevealState copyWith({
    LobbyStatusKind? status,
    Map<int, String>? artistsByTile,
    int? spotlightTileIndex,
    bool clearSpotlight = false,
    List<FloatingReaction>? reactions,
    String? errorMessage,
    bool clearError = false,
    int? reconnectAttempt,
  }) {
    return RevealState(
      status: status ?? this.status,
      artistsByTile: artistsByTile ?? this.artistsByTile,
      spotlightTileIndex: clearSpotlight
          ? null
          : (spotlightTileIndex ?? this.spotlightTileIndex),
      reactions: reactions ?? this.reactions,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      reconnectAttempt: reconnectAttempt ?? this.reconnectAttempt,
    );
  }
}

final revealProvider = NotifierProvider.autoDispose
    .family<RevealNotifier, RevealState, RevealStreamKey>(RevealNotifier.new);

class RevealNotifier extends Notifier<RevealState> {
  RevealNotifier(this.streamKey);

  final RevealStreamKey streamKey;

  StreamSubscription<RevealEvent>? _subscription;
  Timer? _reconnectTimer;
  final math.Random _rng = math.Random();
  bool _disposed = false;

  @override
  RevealState build() {
    _disposed = false;
    ref.onDispose(_cleanup);
    Future.microtask(_connect);
    return const RevealState();
  }

  /// Adds a live floating reaction while capping active animations at
  /// [maxConcurrentFloatingReactions].
  void enqueueReaction(String id, String emoji) {
    final next = List<FloatingReaction>.from(state.reactions)
      ..add(
        FloatingReaction(
          id: id,
          emoji: emoji,
          xFraction: 0.14 + _rng.nextDouble() * 0.72,
          driftX: (_rng.nextDouble() - 0.5) * 44,
        ),
      );
    final capped = next.length > maxConcurrentFloatingReactions
        ? next.sublist(next.length - maxConcurrentFloatingReactions)
        : next;
    state = state.copyWith(reactions: capped);
  }

  void removeReaction(String id) {
    if (_disposed) return;
    final filtered = state.reactions.where((r) => r.id != id).toList();
    if (filtered.length == state.reactions.length) return;
    state = state.copyWith(reactions: filtered);
  }

  void applyHostSpotlight(int? tileIndex) {
    state = tileIndex == null
        ? state.copyWith(clearSpotlight: true)
        : state.copyWith(spotlightTileIndex: tileIndex);
  }

  Future<String?> sendReaction(String emoji) async {
    try {
      await ref
          .read(serverClientProvider)
          .room
          .sendReaction(streamKey.joinCode, streamKey.token, emoji);
      return null;
    } on RoomException catch (error) {
      return error.message;
    } catch (error) {
      return friendlyRoomError(error);
    }
  }

  Future<String?> spotlightTile(int? tileIndex) async {
    try {
      await ref
          .read(serverClientProvider)
          .room
          .spotlightTile(streamKey.joinCode, streamKey.token, tileIndex);
      return null;
    } on RoomException catch (error) {
      return error.message;
    } catch (error) {
      return friendlyRoomError(error);
    }
  }

  void retry() {
    if (_disposed) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    state = state.copyWith(reconnectAttempt: 0, clearError: true);
    _connect();
  }

  void _connect() {
    if (_disposed) return;
    unawaited(_subscription?.cancel());

    final stream = ref
        .read(serverClientProvider)
        .room
        .watchReveal(streamKey.joinCode, streamKey.token);

    _subscription = stream.listen(
      (event) {
        if (_disposed) return;
        if (event.type == RevealEventType.snapshot) {
          final map = <int, String>{
            for (final artist in event.artists ?? const <RevealArtist>[])
              artist.tileIndex: artist.nickname,
          };
          state = state.copyWith(
            status: LobbyStatusKind.live,
            artistsByTile: map,
            spotlightTileIndex: event.tileIndex,
            clearSpotlight: event.tileIndex == null,
            clearError: true,
            reconnectAttempt: 0,
          );
        } else if (event.type == RevealEventType.spotlight) {
          state = event.tileIndex == null
              ? state.copyWith(
                  status: LobbyStatusKind.live,
                  clearSpotlight: true,
                )
              : state.copyWith(
                  status: LobbyStatusKind.live,
                  spotlightTileIndex: event.tileIndex,
                );
        } else if (event.type == RevealEventType.reaction &&
            event.emoji != null) {
          final id =
              event.reactionId ??
              'local-${DateTime.now().microsecondsSinceEpoch}';
          if (state.status != LobbyStatusKind.live) {
            state = state.copyWith(status: LobbyStatusKind.live);
          }
          enqueueReaction(id, event.emoji!);
        }
      },
      onError: (Object error) {
        if (_disposed) return;
        if (error is RoomException &&
            (error.code == RoomErrorCode.unauthorized ||
                error.code == RoomErrorCode.roomNotFound ||
                error.code == RoomErrorCode.invalidCode ||
                error.code == RoomErrorCode.roomNotEnded)) {
          state = state.copyWith(
            status: LobbyStatusKind.error,
            errorMessage: error.message,
          );
          return;
        }
        _scheduleReconnect(friendlyRoomError(error));
      },
      onDone: () {
        if (_disposed) return;
        _scheduleReconnect('Reaction stream closed. Reconnecting…');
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
