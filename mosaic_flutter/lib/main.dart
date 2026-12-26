import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import 'client.dart';
import 'config/app_config.dart';
import 'config/startup_routing.dart';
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
      // Always check saved session first so reloading a tab whose URL still
      // contains `?code=...` resumes the player's or host's active room.
      home: _SessionBootstrapGate(initialJoinCode: initialJoinCode),
    );
  }
}

/// Restores a saved host or player session on browser refresh (unless the URL
/// explicitly points to a different room), retrying automatically on transient
/// errors and clearing storage ONLY when the server declares it invalid.
class _SessionBootstrapGate extends ConsumerStatefulWidget {
  final String? initialJoinCode;

  const _SessionBootstrapGate({this.initialJoinCode});

  @override
  ConsumerState<_SessionBootstrapGate> createState() =>
      _SessionBootstrapGateState();
}

class _SessionBootstrapGateState extends ConsumerState<_SessionBootstrapGate> {
  Widget? _resolvedHome;
  String? _retryError;
  int _attempt = 0;
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  Future<void> _restore() async {
    _retryTimer?.cancel();
    _retryTimer = null;

    if (!mounted) return;
    setState(() {
      _resolvedHome = null;
    });

    final saved = await SessionStorage.load();
    if (!mounted) return;

    final action = StartupAction.resolve(
      saved: saved,
      urlJoinCode: widget.initialJoinCode,
    );

    if (action.kind == StartupActionKind.openJoin) {
      setState(
        () => _resolvedHome = JoinRoomScreen(initialCode: action.joinCode),
      );
      return;
    }

    if (action.kind == StartupActionKind.openHome ||
        action.savedSession == null) {
      setState(() => _resolvedHome = const HomeScreen());
      return;
    }

    final sessionData = action.savedSession!;
    final apiClient = ref.read(serverClientProvider);

    try {
      if (sessionData.role == SavedSessionRole.host) {
        final session = await apiClient.room.resumeHost(
          sessionData.joinCode,
          sessionData.token,
        );
        if (!mounted) return;
        if (session.state == RoomState.ended) {
          setState(
            () => _resolvedHome = RevealScreen(
              joinCode: session.joinCode,
              token: sessionData.token,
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
              hostToken: sessionData.token,
              joinBaseUrl: session.joinBaseUrl,
              initialSnapshot: session.snapshot,
            ),
          );
          return;
        }
        setState(
          () => _resolvedHome = HostLobbyScreen(
            resumedSession: session,
            resumedHostToken: sessionData.token,
          ),
        );
        return;
      }

      // Player / spectator recovery.
      final assignment = await apiClient.room.getMyTile(
        sessionData.joinCode,
        sessionData.token,
      );
      if (!mounted) return;
      if (assignment.state == RoomState.ended) {
        setState(
          () => _resolvedHome = RevealScreen(
            joinCode: assignment.joinCode,
            token: sessionData.token,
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
            playerToken: sessionData.token,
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
        playerToken: sessionData.token,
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
      _scheduleAutoRetry(error.message);
    } catch (error) {
      // Transient network error or server restart: NEVER clear session!
      _scheduleAutoRetry(friendlyRoomError(error));
    }
  }

  void _scheduleAutoRetry(String message) {
    if (!mounted) return;
    _attempt++;
    final delaySeconds = math.min(8, 1 << math.min(_attempt - 1, 3));
    setState(() => _retryError = message);
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: delaySeconds), _restore);
  }

  /// Clears saved session ONLY when the server definitively rejects it.
  static bool _isPermanentSessionError(RoomErrorCode code) =>
      code == RoomErrorCode.roomNotFound ||
      code == RoomErrorCode.unauthorized ||
      code == RoomErrorCode.invalidCode;

  Future<void> _skipToHome() async {
    _retryTimer?.cancel();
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
                      const CircularProgressIndicator(
                        strokeWidth: 3.5,
                        color: MosaicColors.coral,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _retryError == null
                            ? 'Rejoining your room…'
                            : 'Reconnecting…',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (_retryError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _retryError!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 18),
                        MosaicButton(
                          label: 'Retry Now',
                          icon: Icons.refresh_rounded,
                          backgroundColor: MosaicColors.cobalt,
                          expand: true,
                          onPressed: () {
                            _attempt = 0;
                            unawaited(_restore());
                          },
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
