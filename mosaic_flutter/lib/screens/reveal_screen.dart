// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/game_pictures.dart';
import '../state/drawing_provider.dart';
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
/// Everyone (host, players, and spectators) can compare the finished mosaic
/// with the original picture. Players with an assigned tile also get a
/// "Your tile" comparison view (drawn tile vs original tile). Side-by-side on
/// wide screens, with a clear toggle on phones.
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
    final drawingKey = (joinCode: widget.joinCode, token: widget.token);
    final drawing = ref.watch(drawingProvider(drawingKey));
    final picture = GamePictures.byKey(widget.imageKey);

    final joinedMosaic = _framedSquare(
      Column(
        children: [
          for (var r = 0; r < widget.rows; r++)
            Expanded(
              child: Row(
                children: [
                  for (var c = 0; c < widget.cols; c++)
                    Expanded(
                      child: StrokeCanvas(
                        strokes: drawing.renderStrokesForTile(
                          r * widget.cols + c,
                        ),
                        cacheEpoch: drawing.cacheEpochForTile(
                          r * widget.cols + c,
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

    return Scaffold(
      body: MosaicBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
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
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: StatusBanner(
                    icon: Icons.sync_rounded,
                    backgroundColor: MosaicColors.marigoldSoft,
                    textColor: MosaicColors.ink,
                    message: drawing.errorMessage ?? 'Syncing finished mosaic…',
                    actionLabel: 'Retry',
                    onAction: () =>
                        ref.read(drawingProvider(drawingKey).notifier).retry(),
                  ),
                ),
              // View mode switcher (available to host, players, and spectators).
              if (originalView != null || _hasPlayerTile)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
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
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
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
                            strokes: drawing.renderStrokesForTile(tileIndex),
                            cacheEpoch: drawing.cacheEpochForTile(tileIndex),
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
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 10,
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
