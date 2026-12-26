import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../config/game_pictures.dart';
import '../config/round_timer.dart';
import '../state/room_providers.dart';
import '../state/session_storage.dart';
import '../theme/mosaic_theme.dart';
import '../widgets/mosaic_surface.dart';
import 'home_screen.dart';
import 'host_game_screen.dart';
import 'reveal_screen.dart';

/// Host lobby screen displaying QR code, join code, picture chooser, timer
/// selector (60/90/120s), Start button (disabled below 2 players), and live
/// player roster.
class HostLobbyScreen extends ConsumerStatefulWidget {
  final HostRoomSession? resumedSession;
  final String? resumedHostToken;

  const HostLobbyScreen({
    super.key,
    this.resumedSession,
    this.resumedHostToken,
  });

  @override
  ConsumerState<HostLobbyScreen> createState() => _HostLobbyScreenState();
}

class _HostLobbyScreenState extends ConsumerState<HostLobbyScreen> {
  String? _joinCode;
  String? _hostToken;
  String? _joinBaseUrl;
  bool _isCreating = false;
  String? _createError;

  String _selectedImageKey = GamePictures.all.first.key;
  int _selectedDuration = 90;
  bool _isStarting = false;
  String? _startError;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    final resumed = widget.resumedSession;
    if (resumed != null && widget.resumedHostToken != null) {
      _joinCode = resumed.joinCode;
      _hostToken = widget.resumedHostToken;
      _joinBaseUrl = resumed.joinBaseUrl;
      if (resumed.state == RoomState.live) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _openGameScreen(resumed.snapshot);
        });
      } else if (resumed.state == RoomState.ended) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _openRevealScreen(resumed.snapshot);
        });
      }
    } else {
      unawaited(_createRoom());
    }
  }

  Future<void> _createRoom() async {
    if (_isCreating) return;
    setState(() {
      _isCreating = true;
      _createError = null;
    });

    try {
      final created = await ref.read(serverClientProvider).room.createRoom();
      await SessionStorage.saveHost(
        joinCode: created.joinCode,
        hostToken: created.hostToken,
      );
      if (!mounted) return;
      setState(() {
        _joinCode = created.joinCode;
        _hostToken = created.hostToken;
        _joinBaseUrl = created.joinBaseUrl;
        _isCreating = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _createError = friendlyRoomError(error);
        _isCreating = false;
      });
    }
  }

  Future<void> _startGame() async {
    final code = _joinCode;
    final token = _hostToken;
    if (code == null || token == null || _isStarting) return;

    setState(() {
      _isStarting = true;
      _startError = null;
    });

    try {
      final snapshot = await ref
          .read(serverClientProvider)
          .room
          .startRoom(code, token, _selectedImageKey, _selectedDuration);
      if (!mounted) return;
      _openGameScreen(snapshot);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _startError = friendlyRoomError(error);
        _isStarting = false;
      });
    }
  }

  void _openGameScreen(RoomSnapshot snapshot) {
    final code = _joinCode;
    final token = _hostToken;
    final baseUrl = _joinBaseUrl;
    if (_navigated ||
        code == null ||
        token == null ||
        baseUrl == null ||
        !mounted) {
      return;
    }
    _navigated = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => HostGameScreen(
          joinCode: code,
          hostToken: token,
          joinBaseUrl: baseUrl,
          initialSnapshot: snapshot,
        ),
      ),
    );
  }

  void _openRevealScreen(RoomSnapshot snapshot) {
    final code = _joinCode;
    final token = _hostToken;
    if (_navigated || code == null || token == null || !mounted) return;
    _navigated = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => RevealScreen(
          joinCode: code,
          token: token,
          isHost: true,
          rows: snapshot.rows ?? 2,
          cols: snapshot.cols ?? 2,
          imageKey: snapshot.imageKey,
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
    final joinCode = _joinCode;
    final lobbyStatus = joinCode == null
        ? LobbyStatusKind.connecting
        : ref.watch(lobbyProvider(joinCode).select((s) => s.status));

    if (joinCode != null) {
      ref.listen<LobbyState>(lobbyProvider(joinCode), (previous, next) {
        final snapshot = next.snapshot;
        if (snapshot != null && snapshot.state == RoomState.live) {
          _openGameScreen(snapshot);
        } else if (snapshot != null && snapshot.state == RoomState.ended) {
          _openRevealScreen(snapshot);
        } else if (next.isFatalError) {
          unawaited(SessionStorage.clear());
        }
      });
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
                    const SizedBox(width: 14),
                    const MosaicWordmark(markSize: 30, fontSize: 22),
                    const Spacer(),
                    if (joinCode != null) ConnectionPill(status: lobbyStatus),
                  ],
                ),
              ),
              Expanded(
                child: _isCreating
                    ? const _CreatingRoomView()
                    : _createError != null
                    ? _CreateErrorView(
                        message: _createError!,
                        onRetry: _createRoom,
                      )
                    : joinCode == null
                    ? const _CreatingRoomView()
                    : _HostLobbyBody(
                        joinCode: joinCode,
                        joinBaseUrl: _joinBaseUrl ?? '',
                        selectedImageKey: _selectedImageKey,
                        onSelectImage: (key) {
                          setState(() {
                            _selectedImageKey = key;
                            _startError = null;
                          });
                        },
                        selectedDuration: _selectedDuration,
                        onSelectDuration: (seconds) {
                          setState(() => _selectedDuration = seconds);
                        },
                        isStarting: _isStarting,
                        startError: _startError,
                        onStart: _startGame,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreatingRoomView extends StatelessWidget {
  const _CreatingRoomView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: TileCard(
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  strokeWidth: 3.5,
                  color: MosaicColors.coral,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Setting up your lobby…',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Generating a fresh join code and QR link.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _CreateErrorView({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: TileCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: MosaicColors.errorSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: MosaicColors.ink, width: 2),
                  ),
                  child: const Icon(
                    Icons.wifi_off_rounded,
                    color: MosaicColors.errorInk,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Could not create room',
                  style: Theme.of(context).textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                MosaicButton(
                  label: 'Try Again',
                  icon: Icons.refresh_rounded,
                  expand: true,
                  onPressed: onRetry,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HostLobbyBody extends ConsumerWidget {
  final String joinCode;
  final String joinBaseUrl;
  final String selectedImageKey;
  final ValueChanged<String> onSelectImage;
  final int selectedDuration;
  final ValueChanged<int> onSelectDuration;
  final bool isStarting;
  final String? startError;
  final VoidCallback onStart;

  const _HostLobbyBody({
    required this.joinCode,
    required this.joinBaseUrl,
    required this.selectedImageKey,
    required this.onSelectImage,
    required this.selectedDuration,
    required this.onSelectDuration,
    required this.isStarting,
    required this.startError,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final lobby = ref.watch(lobbyProvider(joinCode));
    final joinUri = config.buildJoinUri(
      joinCode,
      serverJoinBaseUrl: joinBaseUrl,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 820;

        final invitePanel = _InviteCard(
          joinCode: joinCode,
          joinUrl: joinUri.toString(),
        );
        final rightColumn = Column(
          children: [
            _PictureChooserCard(
              selectedImageKey: selectedImageKey,
              onSelect: onSelectImage,
              selectedDuration: selectedDuration,
              onSelectDuration: onSelectDuration,
              playerCount: lobby.playerCount,
              isStarting: isStarting,
              startError: startError,
              onStart: onStart,
            ),
            const SizedBox(height: 20),
            _PlayerRosterCard(
              lobby: lobby,
              joinCode: joinCode,
              onRetry: () => ref.read(lobbyProvider(joinCode).notifier).retry(),
            ),
          ],
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 390, child: invitePanel),
                        const SizedBox(width: 24),
                        Expanded(child: rightColumn),
                      ],
                    )
                  : Column(
                      children: [
                        invitePanel,
                        const SizedBox(height: 20),
                        rightColumn,
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _PictureChooserCard extends StatelessWidget {
  final String selectedImageKey;
  final ValueChanged<String> onSelect;
  final int selectedDuration;
  final ValueChanged<int> onSelectDuration;
  final int playerCount;
  final bool isStarting;
  final String? startError;
  final VoidCallback onStart;

  const _PictureChooserCard({
    required this.selectedImageKey,
    required this.onSelect,
    required this.selectedDuration,
    required this.onSelectDuration,
    required this.playerCount,
    required this.isStarting,
    required this.startError,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final canStart = playerCount >= 2;

    return TileCard(
      shadowOffset: const Offset(6, 6),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pick a Picture',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Players draw one secret tile each before the big reveal.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 10.0;
              final perRow = constraints.maxWidth >= 520
                  ? 5
                  : constraints.maxWidth >= 360
                  ? 3
                  : 2;
              final tileWidth =
                  (constraints.maxWidth - spacing * (perRow - 1)) / perRow;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final picture in GamePictures.all)
                    SizedBox(
                      width: tileWidth,
                      child: _PictureOptionTile(
                        picture: picture,
                        isSelected: picture.key == selectedImageKey,
                        onTap: () => onSelect(picture.key),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'ROUND TIMER',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: MosaicColors.inkSoft,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              for (final seconds in RoundTimer.allowedDurations)
                _DurationChip(
                  seconds: seconds,
                  selected: seconds == selectedDuration,
                  onTap: () => onSelectDuration(seconds),
                ),
            ],
          ),
          if (startError != null) ...[
            const SizedBox(height: 14),
            StatusBanner(message: startError!),
          ],
          const SizedBox(height: 18),
          MosaicButton(
            label: isStarting
                ? 'Starting…'
                : canStart
                ? 'Start Game ($playerCount players • ${selectedDuration}s)'
                : 'Need at least 2 players to start',
            icon: Icons.play_arrow_rounded,
            backgroundColor: MosaicColors.coral,
            isLoading: isStarting,
            expand: true,
            onPressed: canStart ? onStart : null,
          ),
        ],
      ),
    );
  }
}

class _DurationChip extends StatelessWidget {
  final int seconds;
  final bool selected;
  final VoidCallback onTap;

  const _DurationChip({
    required this.seconds,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? MosaicColors.cobalt : MosaicColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: MosaicColors.ink, width: 1.8),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: MosaicColors.ink,
                      offset: Offset(2, 2),
                      blurRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: Text(
            '${seconds}s',
            style: TextStyle(
              color: selected ? MosaicColors.surface : MosaicColors.ink,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

class _PictureOptionTile extends StatelessWidget {
  final GamePicture picture;
  final bool isSelected;
  final VoidCallback onTap;

  const _PictureOptionTile({
    required this.picture,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: isSelected
                ? MosaicColors.marigoldSoft
                : MosaicColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? MosaicColors.coral : MosaicColors.ink,
              width: isSelected ? 3 : 1.8,
            ),
            boxShadow: [
              BoxShadow(
                color: isSelected ? MosaicColors.coral : MosaicColors.ink,
                offset: isSelected ? const Offset(3, 3) : const Offset(1, 1),
                blurRadius: 0,
              ),
            ],
          ),
          child: Column(
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Image.asset(
                        picture.assetPath,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 5,
                    left: 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: picture.isEasy
                            ? MosaicColors.mintSoft
                            : MosaicColors.marigoldSoft,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: MosaicColors.ink, width: 1.3),
                      ),
                      child: Text(
                        picture.difficulty.label,
                        style: const TextStyle(
                          color: MosaicColors.ink,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                  if (isSelected)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: MosaicColors.coral,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: MosaicColors.ink,
                            width: 1.8,
                          ),
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: MosaicColors.surface,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                picture.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: MosaicColors.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  final String joinCode;
  final String joinUrl;

  const _InviteCard({
    required this.joinCode,
    required this.joinUrl,
  });

  Future<void> _copy(BuildContext context, String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied!'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return TileCard(
      shadowOffset: const Offset(6, 6),
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: MosaicColors.coral,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: MosaicColors.ink, width: 1.6),
            ),
            child: const Text(
              'SCAN TO JOIN',
              style: TextStyle(
                color: MosaicColors.surface,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: MosaicColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: MosaicColors.ink, width: 2.5),
            ),
            child: QrImageView(
              data: joinUrl,
              version: QrVersions.auto,
              size: 210,
              backgroundColor: MosaicColors.surface,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: MosaicColors.ink,
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: MosaicColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'OR ENTER ROOM CODE',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: MosaicColors.inkMuted,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _copy(context, joinCode, 'Room code'),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: MosaicColors.marigoldSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: MosaicColors.ink, width: 2.4),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  joinCode,
                  style: monoCodeStyle(fontSize: 40, letterSpacing: 10),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: MosaicButton(
                  label: 'Copy Code',
                  icon: Icons.copy_rounded,
                  backgroundColor: MosaicColors.surface,
                  foregroundColor: MosaicColors.ink,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  onPressed: () => _copy(context, joinCode, 'Room code'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MosaicButton(
                  label: 'Copy Link',
                  icon: Icons.link_rounded,
                  backgroundColor: MosaicColors.cobalt,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  onPressed: () => _copy(context, joinUrl, 'Join link'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(
            joinUrl,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: MosaicColors.inkMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerRosterCard extends StatelessWidget {
  final LobbyState lobby;
  final String joinCode;
  final VoidCallback onRetry;

  const _PlayerRosterCard({
    required this.lobby,
    required this.joinCode,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final count = lobby.playerCount;
    final players = lobby.players;

    return TileCard(
      shadowOffset: const Offset(6, 6),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Players in Lobby',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: Container(
                  key: ValueKey<int>(count),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: count > 0
                        ? MosaicColors.cobalt
                        : MosaicColors.canvasDeep,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: MosaicColors.ink, width: 1.8),
                  ),
                  child: Text(
                    '$count',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: count > 0
                          ? MosaicColors.surface
                          : MosaicColors.ink,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            count == 0
                ? 'Waiting for players to join with code $joinCode.'
                : count == 1
                ? '1 player is in — waiting for one more to start!'
                : '$count players are ready — hit Start Game when everyone is in.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (lobby.status == LobbyStatusKind.reconnecting) ...[
            const SizedBox(height: 16),
            StatusBanner(
              icon: Icons.sync_rounded,
              backgroundColor: MosaicColors.marigoldSoft,
              textColor: MosaicColors.ink,
              message: lobby.errorMessage ?? 'Reconnecting to the live lobby…',
              actionLabel: 'Retry',
              onAction: onRetry,
            ),
          ] else if (lobby.status == LobbyStatusKind.error) ...[
            const SizedBox(height: 16),
            StatusBanner(
              message: lobby.errorMessage ?? 'Lost connection to lobby.',
              actionLabel: 'Retry',
              onAction: onRetry,
            ),
          ],
          const SizedBox(height: 20),
          if (lobby.status == LobbyStatusKind.connecting && players.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 34),
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: MosaicColors.cobalt,
                ),
              ),
            )
          else if (players.isEmpty)
            _EmptyLobbyPlaceholder(joinCode: joinCode)
          else
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final player in players)
                  PlayerTileCard(
                    key: ValueKey<int>(player.id),
                    nickname: player.nickname,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _EmptyLobbyPlaceholder extends StatelessWidget {
  final String joinCode;

  const _EmptyLobbyPlaceholder({required this.joinCode});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      decoration: BoxDecoration(
        color: MosaicColors.canvas,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MosaicColors.divider, width: 2),
      ),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final color in [
                MosaicColors.coral,
                MosaicColors.marigold,
                MosaicColors.mint,
                MosaicColors.cobalt,
              ])
                Container(
                  width: 24,
                  height: 24,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: MosaicColors.ink.withValues(alpha: 0.25),
                      width: 1.5,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Your tiles are waiting!',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            'Scan the QR code or enter $joinCode on a phone browser to appear here live.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
