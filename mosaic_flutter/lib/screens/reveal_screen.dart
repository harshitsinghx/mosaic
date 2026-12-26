import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/game_pictures.dart';
import '../state/drawing_provider.dart';
import '../state/reveal_provider.dart';
import '../state/session_storage.dart';
import '../theme/mosaic_theme.dart';
import '../widgets/mosaic_surface.dart';
import '../widgets/picture_tile_view.dart';
import '../widgets/stroke_canvas.dart';
import 'home_screen.dart';
import 'host_lobby_screen.dart';

enum _RevealMode { mosaic, compare, yourTile }

/// Shared reveal screen shown only after the round ends.
///
/// Includes:
/// - Full Mosaic, Compare, and (for players) Your tile comparison modes
/// - Live ephemeral emoji reaction bar + floating reaction overlay (all roles)
/// - "Who drew this?" interactive tile spotlight: host taps broadcast to all
///   screens with a back-of-room readable banner; player taps stay local.
///   The mosaic stays completely seamless when no tile is selected.
class RevealScreen extends ConsumerStatefulWidget {
  final String joinCode;
  final String token;
  final bool isHost;
  final int rows;
  final int cols;
  final String? imageKey;
  final int? playerTileIndex;

  const RevealScreen({
    super.key,
    required this.joinCode,
    required this.token,
    required this.isHost,
    required this.rows,
    required this.cols,
    required this.imageKey,
    this.playerTileIndex,
  });

  @override
  ConsumerState<RevealScreen> createState() => _RevealScreenState();
}

class _RevealScreenState extends ConsumerState<RevealScreen> {
  _RevealMode _mode = _RevealMode.mosaic;
  bool _phoneShowOriginal = false;

  // Local-only tile selection for players/spectators (never sent to server).
  int? _localSelectedTile;
  bool _hasLocalOverride = false;

  bool get _hasPlayerTile =>
      !widget.isHost &&
      widget.playerTileIndex != null &&
      widget.playerTileIndex! >= 0 &&
      widget.playerTileIndex! < widget.rows * widget.cols;

  Future<void> _goHome() async {
    await SessionStorage.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  Future<void> _startNewRound() async {
    await SessionStorage.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HostLobbyScreen()),
      (_) => false,
    );
  }

  void _setMode(_RevealMode next) {
    setState(() {
      _mode = next;
      _phoneShowOriginal = false;
    });
  }

  Future<void> _onTileTapped(int tileIndex, RevealState reveal) async {
    final key = (joinCode: widget.joinCode, token: widget.token);
    if (widget.isHost) {
      final next = reveal.spotlightTileIndex == tileIndex ? null : tileIndex;
      final notifier = ref.read(revealProvider(key).notifier);
      // Instant local feedback while broadcasting to everyone.
      notifier.applyHostSpotlight(next);
      final err = await notifier.spotlightTile(next);
      if (err != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), duration: const Duration(seconds: 2)),
        );
      }
      return;
    }

    // Player / spectator tap affects ONLY this device's screen.
    setState(() {
      final current = _hasLocalOverride
          ? _localSelectedTile
          : reveal.spotlightTileIndex;
      _hasLocalOverride = true;
      _localSelectedTile = current == tileIndex ? null : tileIndex;
    });
  }

  Future<void> _clearSelection(RevealState reveal) async {
    if (widget.isHost) {
      final key = (joinCode: widget.joinCode, token: widget.token);
      final notifier = ref.read(revealProvider(key).notifier);
      notifier.applyHostSpotlight(null);
      await notifier.spotlightTile(null);
      return;
    }
    setState(() {
      _hasLocalOverride = true;
      _localSelectedTile = null;
    });
  }

  Future<void> _sendEmoji(String emoji) async {
    final key = (joinCode: widget.joinCode, token: widget.token);
    final err = await ref
        .read(revealProvider(key).notifier)
        .sendReaction(emoji);
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          duration: const Duration(milliseconds: 1400),
        ),
      );
    }
  }

  Widget _framedSquare(Widget child) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: MosaicColors.ink, width: 3),
          boxShadow: const [
            BoxShadow(
              color: MosaicColors.ink,
              offset: Offset(6, 6),
              blurRadius: 0,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: child,
        ),
      ),
    );
  }

  Widget _framedTile(Widget child) {
    return AspectRatio(
      aspectRatio: widget.rows / widget.cols,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: MosaicColors.ink, width: 3),
          boxShadow: const [
            BoxShadow(
              color: MosaicColors.ink,
              offset: Offset(6, 6),
              blurRadius: 0,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: child,
        ),
      ),
    );
  }

  Widget _buildSideBySideOrToggle({
    required bool isWide,
    required String leftLabel,
    required Color leftColor,
    required Widget leftView,
    required String rightLabel,
    required Color rightColor,
    required Widget rightView,
    required String toggleLeft,
    required String toggleRight,
  }) {
    if (isWide) {
      return Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RevealLabel(text: leftLabel, color: leftColor),
                  const SizedBox(height: 8),
                  Flexible(child: leftView),
                ],
              ),
            ),
            const SizedBox(width: 24),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RevealLabel(text: rightLabel, color: rightColor),
                  const SizedBox(height: 8),
                  Flexible(child: rightView),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        _SegmentedPairToggle(
          leftLabel: toggleLeft,
          rightLabel: toggleRight,
          showRight: _phoneShowOriginal,
          onChanged: (showRight) =>
              setState(() => _phoneShowOriginal = showRight),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Center(
            child: _phoneShowOriginal ? rightView : leftView,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final streamKey = (joinCode: widget.joinCode, token: widget.token);
    final drawing = ref.watch(drawingProvider(streamKey));
    final reveal = ref.watch(revealProvider(streamKey));
    final picture = GamePictures.byKey(widget.imageKey);

    // When the host broadcasts a new spotlight tile, override any local player
    // selection so every screen follows the host immediately.
    ref.listen<RevealState>(revealProvider(streamKey), (prev, next) {
      if (!widget.isHost &&
          prev != null &&
          prev.spotlightTileIndex != next.spotlightTileIndex) {
        setState(() {
          _hasLocalOverride = false;
          _localSelectedTile = null;
        });
      }
    });

    final activeSelectedTile = widget.isHost
        ? reveal.spotlightTileIndex
        : (_hasLocalOverride ? _localSelectedTile : reveal.spotlightTileIndex);

    final validSelectedTile =
        activeSelectedTile != null &&
            activeSelectedTile >= 0 &&
            activeSelectedTile < widget.rows * widget.cols
        ? activeSelectedTile
        : null;

    final joinedMosaic = _framedSquare(
      Column(
        children: [
          for (var r = 0; r < widget.rows; r++)
            Expanded(
              child: Row(
                children: [
                  for (var c = 0; c < widget.cols; c++)
                    Expanded(
                      child: _RevealMosaicTile(
                        tileIndex: r * widget.cols + c,
                        selected: validSelectedTile == (r * widget.cols + c),
                        strokes: drawing.renderStrokesForTile(
                          r * widget.cols + c,
                        ),
                        cacheEpoch: drawing.cacheEpochForTile(
                          r * widget.cols + c,
                        ),
                        onTap: () => unawaited(
                          _onTileTapped(r * widget.cols + c, reveal),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );

    final originalView = picture == null
        ? null
        : _framedSquare(Image.asset(picture.assetPath, fit: BoxFit.cover));

    final tileIndex = widget.playerTileIndex;
    final tileCoords = (_hasPlayerTile && tileIndex != null)
        ? GamePictures.tileCoords(tileIndex: tileIndex, cols: widget.cols)
        : null;

    final selectedCoords = validSelectedTile != null
        ? GamePictures.tileCoords(
            tileIndex: validSelectedTile,
            cols: widget.cols,
          )
        : null;
    final selectedArtist = validSelectedTile != null
        ? reveal.artistNameFor(validSelectedTile)
        : null;
    final selectedIsOwn =
        !widget.isHost &&
        validSelectedTile != null &&
        widget.playerTileIndex == validSelectedTile;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          MosaicBackground(
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    child: SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              MosaicBackButton(onPressed: _goHome),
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
                                    fontSize: 14,
                                    letterSpacing: 2,
                                  ),
                                ),
                              ),
                              Text(
                                'The Reveal!',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ],
                          ),
                          ConnectionPill(
                            status: drawing.status == LobbyStatusKind.error
                                ? LobbyStatusKind.error
                                : drawing.status == LobbyStatusKind.reconnecting
                                ? LobbyStatusKind.reconnecting
                                : LobbyStatusKind.live,
                            label: drawing.status == LobbyStatusKind.live
                                ? 'Finished'
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (drawing.status == LobbyStatusKind.reconnecting)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: StatusBanner(
                        icon: Icons.sync_rounded,
                        backgroundColor: MosaicColors.marigoldSoft,
                        textColor: MosaicColors.ink,
                        message:
                            drawing.errorMessage ?? 'Syncing finished mosaic…',
                        actionLabel: 'Retry',
                        onAction: () {
                          ref.read(drawingProvider(streamKey).notifier).retry();
                          ref.read(revealProvider(streamKey).notifier).retry();
                        },
                      ),
                    ),
                  // View mode switcher (available to host, players, and spectators).
                  if (originalView != null || _hasPlayerTile)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          _ModeTabChip(
                            label: 'Full Mosaic',
                            icon: Icons.grid_view_rounded,
                            selected: _mode == _RevealMode.mosaic,
                            onTap: () => _setMode(_RevealMode.mosaic),
                          ),
                          if (originalView != null)
                            _ModeTabChip(
                              label: 'Compare',
                              icon: Icons.compare_rounded,
                              selected: _mode == _RevealMode.compare,
                              onTap: () => _setMode(_RevealMode.compare),
                            ),
                          if (_hasPlayerTile && picture != null)
                            _ModeTabChip(
                              label: 'Your tile',
                              icon: Icons.crop_square_rounded,
                              selected: _mode == _RevealMode.yourTile,
                              onTap: () => _setMode(_RevealMode.yourTile),
                            ),
                        ],
                      ),
                    ),
                  // "Who drew this?" banner — large on host for back-of-room readability.
                  if (validSelectedTile != null &&
                      selectedCoords != null &&
                      _mode != _RevealMode.yourTile)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                      child: _ArtistBanner(
                        nickname: selectedArtist,
                        isOwnTile: selectedIsOwn,
                        isHostDisplay: widget.isHost,
                        row: selectedCoords.row,
                        col: selectedCoords.col,
                        onClear: () => unawaited(_clearSelection(reveal)),
                      ),
                    ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final isWide = constraints.maxWidth >= 700;

                          if (_mode == _RevealMode.compare &&
                              originalView != null) {
                            return _buildSideBySideOrToggle(
                              isWide: isWide,
                              leftLabel: 'YOUR MOSAIC',
                              leftColor: MosaicColors.coral,
                              leftView: joinedMosaic,
                              rightLabel: 'ORIGINAL',
                              rightColor: MosaicColors.cobalt,
                              rightView: originalView,
                              toggleLeft: 'Mosaic',
                              toggleRight: 'Original',
                            );
                          }

                          if (_mode == _RevealMode.yourTile &&
                              tileIndex != null &&
                              tileCoords != null &&
                              picture != null) {
                            final myDrawingTile = _framedTile(
                              StrokeCanvas(
                                strokes: drawing.renderStrokesForTile(
                                  tileIndex,
                                ),
                                cacheEpoch: drawing.cacheEpochForTile(
                                  tileIndex,
                                ),
                              ),
                            );
                            final myOriginalTile = _framedTile(
                              PictureTileView(
                                assetPath: picture.assetPath,
                                rows: widget.rows,
                                cols: widget.cols,
                                row: tileCoords.row,
                                col: tileCoords.col,
                              ),
                            );
                            return _buildSideBySideOrToggle(
                              isWide: isWide,
                              leftLabel: 'YOUR DRAWING',
                              leftColor: MosaicColors.coral,
                              leftView: myDrawingTile,
                              rightLabel:
                                  'ORIGINAL (R${tileCoords.row + 1} C${tileCoords.col + 1})',
                              rightColor: MosaicColors.cobalt,
                              rightView: myOriginalTile,
                              toggleLeft: 'Your drawing',
                              toggleRight: 'Original',
                            );
                          }

                          return Center(child: joinedMosaic);
                        },
                      ),
                    ),
                  ),
                  // Ephemeral 7-emoji reaction bar (host, players, spectators).
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                    child: _EmojiReactionBar(
                      onReact: (emoji) => unawaited(_sendEmoji(emoji)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        if (widget.isHost)
                          MosaicButton(
                            label: 'New Round',
                            icon: Icons.replay_rounded,
                            backgroundColor: MosaicColors.coral,
                            onPressed: _startNewRound,
                          )
                        else
                          MosaicButton(
                            label: 'Back to Home',
                            icon: Icons.home_rounded,
                            backgroundColor: MosaicColors.surface,
                            foregroundColor: MosaicColors.ink,
                            onPressed: _goHome,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Floating emoji reaction overlay (capped in RevealNotifier).
          IgnorePointer(
            child: _FloatingReactionsOverlay(
              reactions: reveal.reactions,
              onFinished: (id) => ref
                  .read(revealProvider(streamKey).notifier)
                  .removeReaction(id),
            ),
          ),
        ],
      ),
    );
  }
}

/// One tile inside the Reveal mosaic. Completely seamless (no borders, gaps, or
/// labels) when [selected] is false; displays a crisp highlight ring when true.
class _RevealMosaicTile extends StatelessWidget {
  final int tileIndex;
  final bool selected;
  final List<RenderStroke> strokes;
  final int cacheEpoch;
  final VoidCallback onTap;

  const _RevealMosaicTile({
    required this.tileIndex,
    required this.selected,
    required this.strokes,
    required this.cacheEpoch,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: ValueKey('reveal-tile-$tileIndex'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          StrokeCanvas(strokes: strokes, cacheEpoch: cacheEpoch),
          if (selected)
            IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: MosaicColors.cobalt,
                    width: 4,
                  ),
                  color: MosaicColors.cobalt.withValues(alpha: 0.08),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ArtistBanner extends StatelessWidget {
  final String? nickname;
  final bool isOwnTile;
  final bool isHostDisplay;
  final int row;
  final int col;
  final VoidCallback onClear;

  const _ArtistBanner({
    required this.nickname,
    required this.isOwnTile,
    required this.isHostDisplay,
    required this.row,
    required this.col,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final isEmpty = nickname == null || nickname!.trim().isEmpty;
    final label = isEmpty ? 'Nobody drew this one' : nickname!;
    final fontSize = isHostDisplay ? 22.0 : 15.0;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isHostDisplay ? 18 : 12,
        vertical: isHostDisplay ? 10 : 7,
      ),
      decoration: BoxDecoration(
        color: isEmpty ? MosaicColors.canvasDeep : MosaicColors.marigoldSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MosaicColors.ink, width: 2.2),
        boxShadow: const [
          BoxShadow(
            color: MosaicColors.ink,
            offset: Offset(3, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: MosaicColors.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: MosaicColors.ink, width: 1.4),
            ),
            child: Text(
              'R${row + 1} C${col + 1}',
              style: TextStyle(
                color: MosaicColors.ink,
                fontWeight: FontWeight.w800,
                fontSize: isHostDisplay ? 13 : 11,
              ),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: MosaicColors.ink,
              fontWeight: FontWeight.w900,
              fontSize: fontSize,
            ),
          ),
          if (isOwnTile)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: MosaicColors.coral,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: MosaicColors.ink, width: 1.5),
              ),
              child: const Text(
                'You',
                style: TextStyle(
                  color: MosaicColors.surface,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          GestureDetector(
            onTap: onClear,
            child: const Icon(
              Icons.close_rounded,
              size: 18,
              color: MosaicColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmojiReactionBar extends StatelessWidget {
  final ValueChanged<String> onReact;

  const _EmojiReactionBar({required this.onReact});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: MosaicColors.surface,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: MosaicColors.ink, width: 2),
        boxShadow: const [
          BoxShadow(
            color: MosaicColors.ink,
            offset: Offset(2, 2),
            blurRadius: 0,
          ),
        ],
      ),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        alignment: WrapAlignment.center,
        children: [
          for (final emoji in revealAllowedEmojis)
            InkWell(
              onTap: () => onReact(emoji),
              borderRadius: BorderRadius.circular(99),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                child: Text(
                  emoji,
                  style: const TextStyle(fontSize: 22),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FloatingReactionsOverlay extends StatelessWidget {
  final List<FloatingReaction> reactions;
  final ValueChanged<String> onFinished;

  const _FloatingReactionsOverlay({
    required this.reactions,
    required this.onFinished,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          fit: StackFit.expand,
          children: [
            for (final reaction in reactions)
              _FloatingEmoji(
                key: ValueKey(reaction.id),
                reaction: reaction,
                maxWidth: constraints.maxWidth,
                maxHeight: constraints.maxHeight,
                onFinished: () => onFinished(reaction.id),
              ),
          ],
        );
      },
    );
  }
}

class _FloatingEmoji extends StatefulWidget {
  final FloatingReaction reaction;
  final double maxWidth;
  final double maxHeight;
  final VoidCallback onFinished;

  const _FloatingEmoji({
    super.key,
    required this.reaction,
    required this.maxWidth,
    required this.maxHeight,
    required this.onFinished,
  });

  @override
  State<_FloatingEmoji> createState() => _FloatingEmojiState();
}

class _FloatingEmojiState extends State<_FloatingEmoji>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 1800),
          )
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              widget.onFinished();
            }
          })
          ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeOut.transform(_controller.value);
        final opacity = t < 0.72 ? 1.0 : ((1.0 - t) / 0.28).clamp(0.0, 1.0);
        final scale = t < 0.14 ? (0.7 + (t / 0.14) * 0.45) : 1.05;
        final x =
            widget.reaction.xFraction * widget.maxWidth +
            widget.reaction.driftX * t;
        final bottom = 76.0 + t * (widget.maxHeight * 0.56);
        return Positioned(
          left: (x - 18).clamp(8.0, (widget.maxWidth - 44).clamp(8.0, 9999.0)),
          bottom: bottom,
          child: Opacity(
            opacity: opacity,
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: Text(
        widget.reaction.emoji,
        style: const TextStyle(fontSize: 34),
      ),
    );
  }
}

class _ModeTabChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTabChip({
    required this.label,
    required this.icon,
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
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? MosaicColors.cobalt : MosaicColors.surface,
            borderRadius: BorderRadius.circular(99),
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
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? MosaicColors.surface : MosaicColors.ink,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? MosaicColors.surface : MosaicColors.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SegmentedPairToggle extends StatelessWidget {
  final String leftLabel;
  final String rightLabel;
  final bool showRight;
  final ValueChanged<bool> onChanged;

  const _SegmentedPairToggle({
    required this.leftLabel,
    required this.rightLabel,
    required this.showRight,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: MosaicColors.canvasDeep,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MosaicColors.ink, width: 1.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _segment(leftLabel, !showRight, () => onChanged(false)),
          const SizedBox(width: 4),
          _segment(rightLabel, showRight, () => onChanged(true)),
        ],
      ),
    );
  }

  Widget _segment(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color: active ? MosaicColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: active
              ? Border.all(color: MosaicColors.ink, width: 1.5)
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? MosaicColors.ink : MosaicColors.inkSoft,
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class _RevealLabel extends StatelessWidget {
  final String text;
  final Color color;

  const _RevealLabel({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: MosaicColors.ink, width: 1.6),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: MosaicColors.surface,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}
