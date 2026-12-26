// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../config/drawing_palette.dart';
import 'picture_tile_view.dart';

/// Renderable stroke representation (works for both confirmed server strokes
/// and in-progress local strokes).
class RenderStroke {
  final String key;
  final String gestureId;
  final String color;
  final double width;
  final List<StrokePoint> points;

  const RenderStroke({
    required this.key,
    required this.gestureId,
    required this.color,
    required this.width,
    required this.points,
  });

  factory RenderStroke.fromPublic(PublicStroke stroke) => RenderStroke(
    key: '${stroke.tileIndex}:${stroke.clientStrokeId}',
    gestureId: stroke.gestureId,
    color: stroke.color,
    width: stroke.width,
    points: stroke.points,
  );
}

/// Shared tile drawing canvas used across Player, Host, and Reveal screens.
///
/// Renders drawn strokes on an isolated layer (`saveLayer`) above the white
/// backdrop and optional faint guide image, so eraser strokes punch transparent
/// holes (`BlendMode.clear`) through strokes without hiding the guide.
class StrokeCanvas extends StatelessWidget {
  final List<RenderStroke> strokes;
  final RenderStroke? activeStroke;
  final String? guideAssetPath;
  final int rows;
  final int cols;
  final int row;
  final int col;
  final bool showGuide;
  final double guideOpacity;

  const StrokeCanvas({
    super.key,
    required this.strokes,
    this.activeStroke,
    this.guideAssetPath,
    this.rows = 1,
    this.cols = 1,
    this.row = 0,
    this.col = 0,
    this.showGuide = false,
    this.guideOpacity = 0.24,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (showGuide && guideAssetPath != null)
            IgnorePointer(
              child: Opacity(
                opacity: guideOpacity,
                child: PictureTileView(
                  assetPath: guideAssetPath!,
                  rows: rows,
                  cols: cols,
                  row: row,
                  col: col,
                ),
              ),
            ),
          RepaintBoundary(
            child: CustomPaint(
              painter: TileStrokePainter(
                strokes: strokes,
                activeStroke: activeStroke,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Isolated-layer painter shared by player, host, and reveal screens.
///
/// Eraser strokes use `BlendMode.clear` inside `saveLayer`/`restore`, so only
/// previously drawn strokes are erased and anything beneath the canvas (such as
/// the faint guide picture) stays fully visible.
class TileStrokePainter extends CustomPainter {
  final List<RenderStroke> strokes;
  final RenderStroke? activeStroke;

  const TileStrokePainter({
    required this.strokes,
    this.activeStroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.saveLayer(Offset.zero & size, Paint());
    for (final stroke in strokes) {
      _drawStroke(canvas, size, stroke);
    }
    final active = activeStroke;
    if (active != null) {
      _drawStroke(canvas, size, active);
    }
    canvas.restore();
  }

  void _drawStroke(Canvas canvas, Size size, RenderStroke stroke) {
    final pts = stroke.points;
    if (pts.isEmpty) return;

    final isEraser = DrawingPalette.isEraser(stroke.color);
    final strokeWidth = (stroke.width * size.width).clamp(1.0, 64.0);

    final paint = Paint()
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (isEraser) {
      paint.blendMode = BlendMode.clear;
      paint.color = const Color(0x00000000);
    } else {
      paint.blendMode = BlendMode.srcOver;
      paint.color = DrawingPalette.colorForToken(stroke.color);
    }

    if (pts.length == 1) {
      final dot = Offset(pts[0].x * size.width, pts[0].y * size.height);
      final dotPaint = Paint()
        ..blendMode = paint.blendMode
        ..color = paint.color
        ..style = PaintingStyle.fill;
      canvas.drawCircle(dot, strokeWidth / 2, dotPaint);
      return;
    }

    final path = Path()..moveTo(pts[0].x * size.width, pts[0].y * size.height);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].x * size.width, pts[i].y * size.height);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant TileStrokePainter oldDelegate) {
    return oldDelegate.strokes != strokes ||
        oldDelegate.activeStroke != activeStroke;
  }
}
