// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../state/drawing_provider.dart';
import '../state/room_providers.dart';
import '../state/session_storage.dart';
import '../theme/mosaic_theme.dart';
import '../widgets/mosaic_surface.dart';
import '../widgets/stroke_canvas.dart';
import 'home_screen.dart';

/// Host screen shown after starting the game.
///
/// Renders the `rows x cols` grid with live player strokes inside each tile
/// and readable nickname overlays. Never displays the full picture.
class HostGameScreen extends ConsumerWidget {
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

  Future<void> _leaveRoom(BuildContext context) async {
    await SessionStorage.clear();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  Future<void> _copyJoinLink(BuildContext context, WidgetRef ref) async {
    final uri = ref
        .read(appConfigProvider)
        .buildJoinUri(joinCode, serverJoinBaseUrl: joinBaseUrl);
    await Clipboard.setData(ClipboardData(text: uri.toString()));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Late-join link copied!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lobby = ref.watch(lobbyProvider(joinCode));
    final drawingKey = (joinCode: joinCode, token: hostToken);
    final drawing = ref.watch(drawingProvider(drawingKey));
    final snapshot = lobby.snapshot ?? initialSnapshot;

    final rows = snapshot.rows ?? 2;
    final cols = snapshot.cols ?? 2;
    final totalTiles = rows * cols;

    final byTile = <int, LobbyPlayer>{};
    final spectators = <LobbyPlayer>[];
    for (final player in snapshot.players) {
      final index = player.tileIndex;
      if (index != null && index >= 0 && index < totalTiles) {
        byTile[index] = player;
      } else {
        spectators.add(player);
      }
    }

    final isReconnecting =
        lobby.status == LobbyStatusKind.reconnecting ||
        drawing.status == LobbyStatusKind.reconnecting;
    final hasError =
        lobby.status == LobbyStatusKind.error ||
        drawing.status == LobbyStatusKind.error;

    return Scaffold(
      body: MosaicBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Row(
                  children: [
                    MosaicBackButton(onPressed: () => _leaveRoom(context)),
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
                        joinCode,
                        style: monoCodeStyle(fontSize: 15, letterSpacing: 2.5),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      tooltip: 'Copy late-join link',
                      onPressed: () => _copyJoinLink(context, ref),
                      icon: const Icon(Icons.link_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: MosaicColors.surface,
                        foregroundColor: MosaicColors.ink,
                        side: const BorderSide(
                          color: MosaicColors.ink,
                          width: 1.8,
                        ),
                      ),
                    ),
                    const Spacer(),
                    ConnectionPill(
                      status: hasError
                          ? LobbyStatusKind.error
                          : isReconnecting
                          ? LobbyStatusKind.reconnecting
                          : lobby.status,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: Column(
                        children: [
                          if (isReconnecting) ...[
                            StatusBanner(
                              icon: Icons.sync_rounded,
                              backgroundColor: MosaicColors.marigoldSoft,
                              textColor: MosaicColors.ink,
                              message:
                                  drawing.errorMessage ??
                                  lobby.errorMessage ??
                                  'Reconnecting to the live board…',
                              actionLabel: 'Retry',
                              onAction: () {
                                ref
                                    .read(lobbyProvider(joinCode).notifier)
                                    .retry();
                                ref
                                    .read(drawingProvider(drawingKey).notifier)
                                    .retry();
                              },
                            ),
                            const SizedBox(height: 14),
                          ] else if (hasError) ...[
                            StatusBanner(
                              message:
                                  drawing.errorMessage ??
                                  lobby.errorMessage ??
                                  'Lost connection to the room.',
                              actionLabel: 'Retry',
                              onAction: () {
                                ref
                                    .read(lobbyProvider(joinCode).notifier)
                                    .retry();
                                ref
                                    .read(drawingProvider(drawingKey).notifier)
                                    .retry();
                              },
                            ),
                            const SizedBox(height: 14),
                          ],
                          TileCard(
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
                                      'Live Mosaic Board',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.headlineMedium,
                                    ),
                                    _BadgePill(
                                      text: '$rows × $cols Grid',
                                      color: MosaicColors.coral,
                                      textColor: MosaicColors.surface,
                                    ),
                                    _BadgePill(
                                      text:
                                          '${byTile.length} / $totalTiles tiles assigned',
                                      color: MosaicColors.marigoldSoft,
                                      textColor: MosaicColors.ink,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Strokes appear here live as players draw their secret tiles. Late joiners fill open slots.',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 22),
                                AspectRatio(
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
                                                    padding:
                                                        const EdgeInsets.all(5),
                                                    child: _LiveBoardTile(
                                                      row: r,
                                                      col: c,
                                                      player:
                                                          byTile[r * cols + c],
                                                      strokes: drawing
                                                          .strokesForTile(
                                                            r * cols + c,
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
                              ],
                            ),
                          ),
                          if (spectators.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            TileCard(
                              shadowOffset: const Offset(4, 4),
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'Spectators',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleLarge,
                                      ),
                                      const SizedBox(width: 8),
                                      _BadgePill(
                                        text: '${spectators.length}',
                                        color: MosaicColors.canvasDeep,
                                        textColor: MosaicColors.ink,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      for (final spectator in spectators)
                                        PlayerTileCard(
                                          key: ValueKey<int>(spectator.id),
                                          nickname: spectator.nickname,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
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

class _BadgePill extends StatelessWidget {
  final String text;
  final Color color;
  final Color textColor;

  const _BadgePill({
    required this.text,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: MosaicColors.ink, width: 1.6),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _LiveBoardTile extends StatelessWidget {
  final int row;
  final int col;
  final LobbyPlayer? player;
  final List<RenderStroke> strokes;

  const _LiveBoardTile({
    required this.row,
    required this.col,
    required this.player,
    required this.strokes,
  });

  @override
  Widget build(BuildContext context) {
    final assigned = player != null;

    if (!assigned) {
      return Container(
        decoration: BoxDecoration(
          color: MosaicColors.canvas,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: MosaicColors.divider, width: 2),
        ),
        padding: const EdgeInsets.all(8),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              child: Text(
                'R${row + 1} C${col + 1}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: MosaicColors.divider,
                  fontWeight: FontWeight.w800,
                  fontSize: 10,
                ),
              ),
            ),
            Center(
              child: Text(
                'Open slot',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: MosaicColors.inkMuted,
                  fontWeight: FontWeight.w700,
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
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MosaicColors.ink, width: 2.2),
        boxShadow: const [
          BoxShadow(
            color: MosaicColors.ink,
            offset: Offset(2, 2),
            blurRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11.5),
        child: Stack(
          fit: StackFit.expand,
          children: [
            StrokeCanvas(strokes: strokes),
            // High-contrast coordinate badge (always readable over strokes).
            Positioned(
              top: 6,
              left: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: MosaicColors.canvas.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: MosaicColors.ink, width: 1.2),
                ),
                child: Text(
                  'R${row + 1} C${col + 1}',
                  style: const TextStyle(
                    color: MosaicColors.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                    height: 1.1,
                  ),
                ),
              ),
            ),
            // Readable nickname pill anchored at bottom edge.
            Positioned(
              left: 6,
              right: 6,
              bottom: 6,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: MosaicColors.ink.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: MosaicColors.tileColorFor(player!.nickname),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          player!.nickname,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: MosaicColors.surface,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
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
