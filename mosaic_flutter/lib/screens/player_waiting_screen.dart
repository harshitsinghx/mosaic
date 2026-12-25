import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../state/room_providers.dart';
import '../state/session_storage.dart';
import '../theme/mosaic_theme.dart';
import '../widgets/mosaic_surface.dart';
import 'home_screen.dart';
import 'player_tile_screen.dart';

/// Waiting screen shown to a player after joining a room.
///
/// Automatically transitions to [PlayerTileScreen] as soon as `watchRoom`
/// emits `RoomState.live` (no manual refresh required).
class PlayerWaitingScreen extends ConsumerStatefulWidget {
  final JoinedRoom joinedRoom;

  const PlayerWaitingScreen({
    super.key,
    required this.joinedRoom,
  });

  @override
  ConsumerState<PlayerWaitingScreen> createState() =>
      _PlayerWaitingScreenState();
}

class _PlayerWaitingScreenState extends ConsumerState<PlayerWaitingScreen> {
  bool _navigatedToGame = false;

  void _openTileScreen() {
    if (_navigatedToGame || !mounted) return;
    _navigatedToGame = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PlayerTileScreen(
          joinCode: widget.joinedRoom.joinCode,
          playerToken: widget.joinedRoom.playerToken,
          nickname: widget.joinedRoom.nickname,
        ),
      ),
    );
  }

  Future<void> _leaveLobby() async {
    await SessionStorage.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final joinedRoom = widget.joinedRoom;
    final lobby = ref.watch(lobbyProvider(joinedRoom.joinCode));

    ref.listen<LobbyState>(lobbyProvider(joinedRoom.joinCode), (
      previous,
      next,
    ) {
      final snapshot = next.snapshot;
      if (snapshot != null && snapshot.state == RoomState.live) {
        _openTileScreen();
      } else if (next.isFatalError) {
        unawaited(SessionStorage.clear());
      }
    });

    if (lobby.snapshot?.state == RoomState.live) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openTileScreen());
    }

    return Scaffold(
      body: MosaicBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Row(
                  children: [
                    MosaicBackButton(onPressed: _leaveLobby),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: MosaicColors.marigoldSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: MosaicColors.ink, width: 1.8),
                      ),
                      child: Text(
                        joinedRoom.joinCode,
                        style: monoCodeStyle(fontSize: 15, letterSpacing: 2.5),
                      ),
                    ),
                    const Spacer(),
                    ConnectionPill(status: lobby.status),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        children: [
                          TileCard(
                            shadowOffset: const Offset(6, 6),
                            color: MosaicColors.surfaceTint,
                            padding: const EdgeInsets.all(26),
                            child: Column(
                              children: [
                                MosaicAvatar(
                                  seed: joinedRoom.nickname,
                                  size: 72,
                                ),
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: MosaicColors.mintSoft,
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(
                                      color: MosaicColors.ink,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: const Text(
                                    "YOU'RE IN!",
                                    style: TextStyle(
                                      color: MosaicColors.ink,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  joinedRoom.nickname,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineLarge,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Keep this page open and look at the host screen. Waiting for the host to start the game…',
                                  textAlign: TextAlign.center,
                                  style:
                                      Theme.of(
                                        context,
                                      ).textTheme.bodyMedium?.copyWith(
                                        height: 1.45,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          if (lobby.status == LobbyStatusKind.reconnecting) ...[
                            const SizedBox(height: 16),
                            StatusBanner(
                              icon: Icons.sync_rounded,
                              backgroundColor: MosaicColors.marigoldSoft,
                              textColor: MosaicColors.ink,
                              message:
                                  lobby.errorMessage ??
                                  'Reconnecting to the lobby…',
                              actionLabel: 'Retry',
                              onAction: () => ref
                                  .read(
                                    lobbyProvider(joinedRoom.joinCode).notifier,
                                  )
                                  .retry(),
                            ),
                          ] else if (lobby.status == LobbyStatusKind.error) ...[
                            const SizedBox(height: 16),
                            StatusBanner(
                              message:
                                  lobby.errorMessage ??
                                  'Could not stay connected to the lobby.',
                              actionLabel: 'Retry',
                              onAction: () => ref
                                  .read(
                                    lobbyProvider(joinedRoom.joinCode).notifier,
                                  )
                                  .retry(),
                            ),
                          ],
                          const SizedBox(height: 20),
                          TileCard(
                            shadowOffset: const Offset(4, 4),
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Everyone Here',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleLarge,
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: MosaicColors.cobalt,
                                        borderRadius: BorderRadius.circular(99),
                                        border: Border.all(
                                          color: MosaicColors.ink,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Text(
                                        '${lobby.playerCount}',
                                        style: const TextStyle(
                                          color: MosaicColors.surface,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                if (lobby.status ==
                                        LobbyStatusKind.connecting &&
                                    lobby.players.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 20),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 3,
                                        color: MosaicColors.cobalt,
                                      ),
                                    ),
                                  )
                                else if (lobby.players.isEmpty)
                                  PlayerTileCard(
                                    nickname: joinedRoom.nickname,
                                    isYou: true,
                                  )
                                else
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      for (final player in lobby.players)
                                        PlayerTileCard(
                                          key: ValueKey<int>(player.id),
                                          nickname: player.nickname,
                                          isYou:
                                              player.nickname.toLowerCase() ==
                                              joinedRoom.nickname.toLowerCase(),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
