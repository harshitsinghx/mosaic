// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/game_pictures.dart';
import '../state/drawing_provider.dart';
import '../state/session_storage.dart';
import '../theme/mosaic_theme.dart';
import '../widgets/mosaic_surface.dart';
import '../widgets/stroke_canvas.dart';
import 'home_screen.dart';
import 'host_lobby_screen.dart';

/// Shared reveal screen displaying the finished joined mosaic with zero gaps
/// and zero tile labels. Host also gets Compare Original & New Round buttons.
class RevealScreen extends ConsumerStatefulWidget {
  final String joinCode;
  final String token;
  final bool isHost;
  final int rows;
  final int cols;
  final String? imageKey;

  const RevealScreen({
    super.key,
    required this.joinCode,
    required this.token,
    required this.isHost,
    required this.rows,
    required this.cols,
    required this.imageKey,
  });

  @override
  ConsumerState<RevealScreen> createState() => _RevealScreenState();
}

class _RevealScreenState extends ConsumerState<RevealScreen> {
  bool _compareOriginal = false;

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

  @override
  Widget build(BuildContext context) {
    final drawingKey = (joinCode: widget.joinCode, token: widget.token);
    final drawing = ref.watch(drawingProvider(drawingKey));
    final picture = GamePictures.byKey(widget.imageKey);

    final joinedMosaic = AspectRatio(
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
          child: Column(
            children: [
              for (var r = 0; r < widget.rows; r++)
                Expanded(
                  child: Row(
                    children: [
                      for (var c = 0; c < widget.cols; c++)
                        Expanded(
                          child: StrokeCanvas(
                            strokes: drawing
                                .strokesForTile(r * widget.cols + c)
                                .map(RenderStroke.fromPublic)
                                .toList(),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final originalView = picture == null
        ? null
        : AspectRatio(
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
                child: Image.asset(picture.assetPath, fit: BoxFit.cover),
              ),
            ),
          );

    return Scaffold(
      body: MosaicBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    MosaicBackButton(onPressed: _goHome),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: MosaicColors.marigoldSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: MosaicColors.ink, width: 1.8),
                      ),
                      child: Text(
                        widget.joinCode,
                        style: monoCodeStyle(fontSize: 14, letterSpacing: 2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'The Reveal!',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Spacer(),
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
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 700;
                      if (_compareOriginal && originalView != null) {
                        if (isWide) {
                          return Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _RevealLabel(
                                        text: 'YOUR MOSAIC',
                                        color: MosaicColors.coral,
                                      ),
                                      const SizedBox(height: 8),
                                      Flexible(child: joinedMosaic),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 24),
                                Flexible(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _RevealLabel(
                                        text: 'ORIGINAL',
                                        color: MosaicColors.cobalt,
                                      ),
                                      const SizedBox(height: 8),
                                      Flexible(child: originalView),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _RevealLabel(
                                text: 'ORIGINAL',
                                color: MosaicColors.cobalt,
                              ),
                              const SizedBox(height: 8),
                              Flexible(child: originalView),
                            ],
                          ),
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
                    if (originalView != null && widget.isHost)
                      MosaicButton(
                        label: _compareOriginal
                            ? 'Show Mosaic'
                            : 'Compare Original',
                        icon: _compareOriginal
                            ? Icons.grid_view_rounded
                            : Icons.compare_rounded,
                        backgroundColor: MosaicColors.cobalt,
                        onPressed: () => setState(
                          () => _compareOriginal = !_compareOriginal,
                        ),
                      ),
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
