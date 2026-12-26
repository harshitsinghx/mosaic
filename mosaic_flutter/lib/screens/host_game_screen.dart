import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../state/drawing_provider.dart';
import '../state/room_providers.dart';
import '../state/session_storage.dart';
import '../theme/mosaic_theme.dart';
import '../widgets/countdown_pill.dart';
import '../widgets/mosaic_surface.dart';
import '../widgets/stroke_canvas.dart';
import 'home_screen.dart';
import 'reveal_screen.dart';

/// Single-screen (non-scrolling) host board showing the live `rows x cols` grid,
/// compact header with server-synced countdown + "End now", and per-tile
/// moderation (clear tile / remove player with confirmation).
class HostGameScreen extends ConsumerStatefulWidget {
  final String joinCode;
  final String hostToken;
  final String joinBaseUrl;
  final RoomSnapshot initialSnapshot;

  const HostGameScreen({
    super.key,
    required this.joinCode,
    required this.hostToken,
    required this.joinBaseUrl,
    required this.initialSnapshot,
  });

  @override
  ConsumerState<HostGameScreen> createState() => _HostGameScreenState();
}

class _HostGameScreenState extends ConsumerState<HostGameScreen> {
  bool _isFinishing = false;
  bool _navigatedToReveal = false;

  DrawingStreamKey get _drawingKey =>
      (joinCode: widget.joinCode, token: widget.hostToken);

  Future<void> _leaveRoom() async {
    await SessionStorage.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  Future<void> _copyJoinLink() async {
    final uri = ref
        .read(appConfigProvider)
        .buildJoinUri(widget.joinCode, serverJoinBaseUrl: widget.joinBaseUrl);
    await Clipboard.setData(ClipboardData(text: uri.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Late-join link copied!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _finishRoom() async {
    if (_isFinishing || _navigatedToReveal) return;
    setState(() => _isFinishing = true);
    try {
      final snapshot = await ref
          .read(serverClientProvider)
          .room
          .finishRoom(widget.joinCode, widget.hostToken);
      if (!mounted) return;
      _openReveal(snapshot);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isFinishing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyRoomError(error))),
      );
    }
  }

  void _openReveal(RoomSnapshot snapshot) {
    if (_navigatedToReveal || !mounted) return;
    _navigatedToReveal = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => RevealScreen(
          joinCode: widget.joinCode,
          token: widget.hostToken,
          isHost: true,
          rows: snapshot.rows ?? widget.initialSnapshot.rows ?? 2,
          cols: snapshot.cols ?? widget.initialSnapshot.cols ?? 2,
          imageKey: snapshot.imageKey ?? widget.initialSnapshot.imageKey,
        ),
      ),
    );
  }

  Future<void> _confirmClearTile(int tileIndex, String nickname) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Clear $nickname's tile?"),
        content: const Text(
          'This erases all strokes on this tile for everyone right away.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: MosaicColors.coral,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear Tile'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref
          .read(serverClientProvider)
          .room
          .clearTile(widget.joinCode, widget.hostToken, tileIndex);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyRoomError(error))),
      );
    }
  }

  Future<void> _confirmRemovePlayer(LobbyPlayer player) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${player.nickname}?'),
        content: const Text(
          'Their strokes will be deleted, their token will stop working, and their tile will open up for a new player.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: MosaicColors.coralDeep,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref
          .read(serverClientProvider)
          .room
          .removePlayer(widget.joinCode, widget.hostToken, player.id);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyRoomError(error))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lobby = ref.watch(lobbyProvider(widget.joinCode));
    // Only watch stream status/error at board level — individual tiles watch
    // their own cached stroke list via `.select(...)` so only the changed tile
    // rebuilds and repaints.
    final drawingStatus = ref.watch(
      drawingProvider(_drawingKey).select((s) => s.status),
    );
    final drawingError = ref.watch(
      drawingProvider(_drawingKey).select((s) => s.errorMessage),
    );
    final snapshot = lobby.snapshot ?? widget.initialSnapshot;

    ref.listen<LobbyState>(lobbyProvider(widget.joinCode), (prev, next) {
      final snap = next.snapshot;
      if (snap != null && snap.state == RoomState.ended) {
        _openReveal(snap);
      }
    });

    if (snapshot.state == RoomState.ended) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openReveal(snapshot),
      );
    }

    final rows = snapshot.rows ?? 2;
    final cols = snapshot.cols ?? 2;
    final totalTiles = rows * cols;
    final endsAt = snapshot.endsAt;

    final byTile = <int, LobbyPlayer>{};
    var spectatorCount = 0;
    for (final player in snapshot.players) {
      final index = player.tileIndex;
      if (index != null && index >= 0 && index < totalTiles) {
        byTile[index] = player;
      } else {
        spectatorCount++;
      }
    }

    final isReconnecting =
        lobby.status == LobbyStatusKind.reconnecting ||
        drawingStatus == LobbyStatusKind.reconnecting;
    final hasError =
        lobby.status == LobbyStatusKind.error ||
        drawingStatus == LobbyStatusKind.error;

    return Scaffold(
      body: MosaicBackground(
        showCornerTiles: false,
        child: SafeArea(
          child: Column(
            children: [
              // Compact header: single row on laptop, wraps cleanly on phone.
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          MosaicBackButton(onPressed: _leaveRoom),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: MosaicColors.marigoldSoft,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: MosaicColors.ink,
                                width: 1.8,
                              ),
                            ),
                            child: Text(
                              widget.joinCode,
                              style: monoCodeStyle(
                                fontSize: 13,
                                letterSpacing: 2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            tooltip: 'Copy late-join link',
                            onPressed: _copyJoinLink,
                            icon: const Icon(Icons.link_rounded, size: 18),
                            constraints: const BoxConstraints.tightFor(
                              width: 36,
                              height: 36,
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor: MosaicColors.surface,
                              foregroundColor: MosaicColors.ink,
                              side: const BorderSide(
                                color: MosaicColors.ink,
                                width: 1.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (endsAt != null)
                            CountdownPill(
                              endsAt: endsAt,
                              serverOffset: lobby.serverOffset,
                              onExpired: _finishRoom,
                            ),
                          MosaicButton(
                            label: _isFinishing ? 'Ending…' : 'End now',
                            icon: Icons.stop_circle_outlined,
                            backgroundColor: MosaicColors.coral,
                            isLoading: _isFinishing,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            onPressed: _finishRoom,
                          ),
                          ConnectionPill(
                            status: hasError
                                ? LobbyStatusKind.error
                                : isReconnecting
                                ? LobbyStatusKind.reconnecting
                                : lobby.status,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (isReconnecting || hasError)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                  child: StatusBanner(
                    icon: hasError
                        ? Icons.error_outline_rounded
                        : Icons.sync_rounded,
                    backgroundColor: hasError
                        ? MosaicColors.errorSoft
                        : MosaicColors.marigoldSoft,
                    textColor: hasError
                        ? MosaicColors.errorInk
                        : MosaicColors.ink,
                    message:
                        drawingError ??
                        lobby.errorMessage ??
                        'Reconnecting to the live board…',
                    actionLabel: 'Retry',
                    onAction: () {
                      ref.read(lobbyProvider(widget.joinCode).notifier).retry();
                      ref.read(drawingProvider(_drawingKey).notifier).retry();
                    },
                  ),
                ),
              // Expanded square grid always fits inside remaining viewport!
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Column(
                        children: [
                          for (var r = 0; r < rows; r++)
                            Expanded(
                              child: Row(
                                children: [
                                  for (var c = 0; c < cols; c++)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: RepaintBoundary(
                                          child: _LiveBoardTile(
                                            row: r,
                                            col: c,
                                            tileIndex: r * cols + c,
                                            drawingKey: _drawingKey,
                                            player: byTile[r * cols + c],
                                            onClear: (player) =>
                                                _confirmClearTile(
                                                  r * cols + c,
                                                  player.nickname,
                                                ),
                                            onRemove: _confirmRemovePlayer,
                                          ),
                                        ),
                                      ),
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
              if (spectatorCount > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '$spectatorCount spectator${spectatorCount == 1 ? '' : 's'} watching',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: MosaicColors.inkMuted,
                      fontWeight: FontWeight.w700,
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

class _LiveBoardTile extends ConsumerWidget {
  final int row;
  final int col;
  final int tileIndex;
  final DrawingStreamKey drawingKey;
  final LobbyPlayer? player;
  final ValueChanged<LobbyPlayer> onClear;
  final ValueChanged<LobbyPlayer> onRemove;

  const _LiveBoardTile({
    required this.row,
    required this.col,
    required this.tileIndex,
    required this.drawingKey,
    required this.player,
    required this.onClear,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assignedPlayer = player;
    if (assignedPlayer == null) {
      return Container(
        decoration: BoxDecoration(
          color: MosaicColors.canvas,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: MosaicColors.divider, width: 2),
        ),
        padding: const EdgeInsets.all(6),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              child: Text(
                'R${row + 1} C${col + 1}',
                style: const TextStyle(
                  color: MosaicColors.divider,
                  fontWeight: FontWeight.w800,
                  fontSize: 9,
                ),
              ),
            ),
            const Center(
              child: Text(
                'Open slot',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: MosaicColors.inkMuted,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MosaicColors.ink, width: 2),
        boxShadow: const [
          BoxShadow(
            color: MosaicColors.ink,
            offset: Offset(2, 2),
            blurRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _SelectiveTileCanvas(drawingKey: drawingKey, tileIndex: tileIndex),
            Positioned(
              top: 4,
              left: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: MosaicColors.canvas.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: MosaicColors.ink, width: 1),
                ),
                child: Text(
                  'R${row + 1} C${col + 1}',
                  style: const TextStyle(
                    color: MosaicColors.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 9,
                    height: 1.0,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 2,
              right: 2,
              child: PopupMenuButton<String>(
                tooltip: 'Moderate ${assignedPlayer.nickname}',
                padding: EdgeInsets.zero,
                onSelected: (value) {
                  if (value == 'clear') {
                    onClear(assignedPlayer);
                  } else if (value == 'remove') {
                    onRemove(assignedPlayer);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'clear',
                    child: Row(
                      children: [
                        Icon(Icons.cleaning_services_rounded, size: 18),
                        SizedBox(width: 8),
                        Text('Clear tile'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'remove',
                    child: Row(
                      children: [
                        Icon(
                          Icons.person_remove_rounded,
                          size: 18,
                          color: MosaicColors.coralDeep,
                        ),
                        SizedBox(width: 8),
                        Text('Remove player'),
                      ],
                    ),
                  ),
                ],
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: MosaicColors.canvas.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                    border: Border.all(color: MosaicColors.ink, width: 1),
                  ),
                  child: const Icon(
                    Icons.more_vert_rounded,
                    size: 14,
                    color: MosaicColors.ink,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 4,
              right: 4,
              bottom: 4,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: MosaicColors.ink.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: MosaicColors.tileColorFor(
                            assignedPlayer.nickname,
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          assignedPlayer.nickname,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: MosaicColors.surface,
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Watches ONLY [tileIndex]'s cached stroke list reference so updates to other
/// tiles never trigger a rebuild or `saveLayer` repaint here.
class _SelectiveTileCanvas extends ConsumerWidget {
  final DrawingStreamKey drawingKey;
  final int tileIndex;

  const _SelectiveTileCanvas({
    required this.drawingKey,
    required this.tileIndex,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strokes = ref.watch(
      drawingProvider(
        drawingKey,
      ).select((s) => s.renderStrokesForTile(tileIndex)),
    );
    final cacheEpoch = ref.watch(
      drawingProvider(
        drawingKey,
      ).select((s) => s.cacheEpochForTile(tileIndex)),
    );
    return StrokeCanvas(strokes: strokes, cacheEpoch: cacheEpoch);
  }
}
