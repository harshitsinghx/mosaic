// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import 'client.dart';
import 'config/app_config.dart';
import 'screens/home_screen.dart';
import 'screens/host_game_screen.dart';
import 'screens/host_lobby_screen.dart';
import 'screens/join_room_screen.dart';
import 'screens/player_tile_screen.dart';
import 'screens/player_waiting_screen.dart';
import 'screens/reveal_screen.dart';
import 'state/room_providers.dart';
import 'state/session_storage.dart';
import 'theme/mosaic_theme.dart';
import 'widgets/mosaic_surface.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeClient();
  final initialJoinCode = AppConfig.readInitialJoinCode();
  runApp(
    ProviderScope(
      child: MosaicApp(initialJoinCode: initialJoinCode),
    ),
  );
}

class MosaicApp extends StatelessWidget {
  final String? initialJoinCode;

  const MosaicApp({super.key, this.initialJoinCode});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mosaic',
      debugShowCheckedModeBanner: false,
      theme: buildMosaicTheme(),
      home: initialJoinCode != null && initialJoinCode!.isNotEmpty
          ? JoinRoomScreen(initialCode: initialJoinCode)
          : const _SessionBootstrapGate(),
    );
  }
}

/// Restores a saved host or player session on browser refresh, clearing invalid
/// or expired sessions and returning to [HomeScreen] cleanly.
class _SessionBootstrapGate extends StatefulWidget {
  const _SessionBootstrapGate();

  @override
  State<_SessionBootstrapGate> createState() => _SessionBootstrapGateState();
}

class _SessionBootstrapGateState extends State<_SessionBootstrapGate> {
  Widget? _resolvedHome;
  String? _retryError;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    setState(() {
      _resolvedHome = null;
      _retryError = null;
    });

    final saved = await SessionStorage.load();
    if (!mounted) return;
    if (saved == null) {
      setState(() => _resolvedHome = const HomeScreen());
      return;
    }

    try {
      if (saved.role == SavedSessionRole.host) {
        final session = await client.room.resumeHost(
          saved.joinCode,
          saved.token,
        );
        if (!mounted) return;
        if (session.state == RoomState.ended) {
          setState(
            () => _resolvedHome = RevealScreen(
              joinCode: session.joinCode,
              token: saved.token,
              isHost: true,
              rows: session.snapshot.rows ?? 2,
              cols: session.snapshot.cols ?? 2,
              imageKey: session.snapshot.imageKey,
            ),
          );
          return;
        }
        if (session.state == RoomState.live) {
          setState(
            () => _resolvedHome = HostGameScreen(
              joinCode: session.joinCode,
              hostToken: saved.token,
              joinBaseUrl: session.joinBaseUrl,
              initialSnapshot: session.snapshot,
            ),
          );
          return;
        }
        setState(
          () => _resolvedHome = HostLobbyScreen(
            resumedSession: session,
            resumedHostToken: saved.token,
          ),
        );
        return;
      }

      // Player / spectator recovery.
      final assignment = await client.room.getMyTile(
        saved.joinCode,
        saved.token,
      );
      if (!mounted) return;
      if (assignment.state == RoomState.ended) {
        setState(
          () => _resolvedHome = RevealScreen(
            joinCode: assignment.joinCode,
            token: saved.token,
            isHost: false,
            rows: assignment.rows ?? 2,
            cols: assignment.cols ?? 2,
            imageKey: assignment.imageKey,
            playerTileIndex: assignment.tileIndex,
          ),
        );
        return;
      }
      if (assignment.state == RoomState.live) {
        setState(
          () => _resolvedHome = PlayerTileScreen(
            joinCode: assignment.joinCode,
            playerToken: saved.token,
            nickname: assignment.nickname,
            initialAssignment: assignment,
          ),
        );
        return;
      }

      final joined = JoinedRoom(
        joinCode: assignment.joinCode,
        state: assignment.state,
        nickname: assignment.nickname,
        playerToken: saved.token,
        joinedAt: assignment.joinedAt,
        imageKey: assignment.imageKey,
        rows: assignment.rows,
        cols: assignment.cols,
        tileIndex: assignment.tileIndex,
        durationSeconds: assignment.durationSeconds,
        endsAt: assignment.endsAt,
        endedAt: assignment.endedAt,
        serverNow: assignment.serverNow,
      );
      setState(
        () => _resolvedHome = PlayerWaitingScreen(joinedRoom: joined),
      );
    } on RoomException catch (error) {
      if (_isPermanentSessionError(error.code)) {
        await SessionStorage.clear();
        if (!mounted) return;
        setState(() => _resolvedHome = const HomeScreen());
        return;
      }
      if (!mounted) return;
      setState(() => _retryError = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _retryError = friendlyRoomError(error));
    }
  }

  static bool _isPermanentSessionError(RoomErrorCode code) =>
      code == RoomErrorCode.roomNotFound ||
      code == RoomErrorCode.unauthorized ||
      code == RoomErrorCode.roomEnded ||
      code == RoomErrorCode.invalidCode;

  Future<void> _skipToHome() async {
    await SessionStorage.clear();
    if (!mounted) return;
    setState(() {
      _retryError = null;
      _resolvedHome = const HomeScreen();
    });
  }

  @override
  Widget build(BuildContext context) {
    final home = _resolvedHome;
    if (home != null) return home;

    return Scaffold(
      body: MosaicBackground(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: TileCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const MosaicWordmark(markSize: 36, fontSize: 28),
                      const SizedBox(height: 22),
                      if (_retryError == null) ...[
                        const CircularProgressIndicator(
                          strokeWidth: 3.5,
                          color: MosaicColors.coral,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Rejoining your room…',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ] else ...[
                        Text(
                          _retryError!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 18),
                        MosaicButton(
                          label: 'Retry',
                          icon: Icons.refresh_rounded,
                          backgroundColor: MosaicColors.cobalt,
                          expand: true,
                          onPressed: _restore,
                        ),
                        const SizedBox(height: 10),
                        MosaicButton(
                          label: 'Start Fresh',
                          backgroundColor: MosaicColors.surface,
                          foregroundColor: MosaicColors.ink,
                          expand: true,
                          onPressed: _skipToHome,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
