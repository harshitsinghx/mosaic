import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:mosaic_client/mosaic_client.dart';

import '../config/drawing_palette.dart';
import '../config/fill_bucket.dart';
import 'picture_tile_view.dart';

/// Renderable stroke or fill representation (works for both confirmed server
/// items and in-progress local strokes).
class RenderStroke {
  final String key;
  final String gestureId;
  final String color;
  final double width;
  final List<StrokePoint> points;
  final String? fillData;
  DecodedFill? _cachedDecodedFill;
  bool _fillDecoded = false;

  RenderStroke({
    required this.key,
    required this.gestureId,
    required this.color,
    required this.width,
    required this.points,
    this.fillData,
  });

  /// Lazily decodes compact row spans once so host, player, and reveal
  /// canvases only paint rects and never recompute flood fill.
  DecodedFill? get decodedFill {
    final raw = fillData;
    if (raw == null) return null;
    if (!_fillDecoded) {
      _cachedDecodedFill = FillBucket.decodeSpans(raw);
      _fillDecoded = true;
    }
    return _cachedDecodedFill;
  }

  factory RenderStroke.fromPublic(PublicStroke stroke) => RenderStroke(
    key: '${stroke.tileIndex}:${stroke.clientStrokeId}',
    gestureId: stroke.gestureId,
    color: stroke.color,
    width: stroke.width,
    points: stroke.points,
    fillData: stroke.fillData,
  );
}

/// Incremental offscreen raster cache for one tile's finished strokes.
///
/// - On append-only updates (normal live drawing), paints ONLY the new
///   segments on top of the cached transparent `ui.Image` in O(Δ) time.
/// - Eraser strokes use `BlendMode.clear` directly on the transparent offscreen
///   `PictureRecorder`, so erased pixels become transparent and keep the faint
///   guide picture visible underneath without needing `saveLayer`.
/// - Rebuilds the full tile image only when [cacheEpoch] changes (undo, clear,
///   or out-of-order insert) or when the pixel size changes.
class TileStrokeLayerCache {
  ui.Image? _image;
  int _width = 0;
  int _height = 0;
  int _epoch = -1;
  int _bakedCount = 0;
  String? _bakedFirstKey;
  String? _bakedLastKey;
  int _version = 0;

  ui.Image? get image => _image;
  int get bakedCount => _bakedCount;
  int get version => _version;

  /// Updates the cached image for [strokes] at pixel dimensions ([width], [height]).
  void update({
    required List<RenderStroke> strokes,
    required int width,
    required int height,
    required int cacheEpoch,
  }) {
    if (width <= 0 || height <= 0) return;

    if (strokes.isEmpty) {
      if (_image != null || _bakedCount != 0) {
        _image?.dispose();
        _image = null;
        _bakedCount = 0;
        _bakedFirstKey = null;
        _bakedLastKey = null;
        _width = width;
        _height = height;
        _epoch = cacheEpoch;
        _version++;
      }
      return;
    }

    final sizeChanged = width != _width || height != _height;
    final epochChanged = cacheEpoch != _epoch;
    final firstKey = strokes.first.key;
    final lastKey = strokes.last.key;

    // Fast path: nothing changed since last update.
    if (!sizeChanged &&
        !epochChanged &&
        strokes.length == _bakedCount &&
        firstKey == _bakedFirstKey &&
        lastKey == _bakedLastKey) {
      return;
    }

    final canAppendIncrementally =
        !sizeChanged &&
        !epochChanged &&
        _image != null &&
        _bakedCount > 0 &&
        strokes.length > _bakedCount &&
        firstKey == _bakedFirstKey &&
        strokes[_bakedCount - 1].key == _bakedLastKey;

    final logicalSize = ui.Size(width.toDouble(), height.toDouble());
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);

    final startIndex = canAppendIncrementally ? _bakedCount : 0;
    if (canAppendIncrementally && _image != null) {
      // Copy previous transparent layer verbatim (including erased holes).
      canvas.drawImage(
        _image!,
        ui.Offset.zero,
        Paint()..blendMode = BlendMode.src,
      );
    }

    for (var i = startIndex; i < strokes.length; i++) {
      TileStrokePainter.drawStroke(canvas, logicalSize, strokes[i]);
    }

    final picture = recorder.endRecording();
    final nextImage = picture.toImageSync(width, height);
    picture.dispose();

    _image?.dispose();
    _image = nextImage;
    _width = width;
    _height = height;
    _epoch = cacheEpoch;
    _bakedCount = strokes.length;
    _bakedFirstKey = firstKey;
    _bakedLastKey = lastKey;
    _version++;
  }

  void dispose() {
    _image?.dispose();
    _image = null;
    _bakedCount = 0;
    _bakedFirstKey = null;
    _bakedLastKey = null;
  }
}

/// Shared tile drawing canvas used across Player, Host, and Reveal screens.
///
/// Uses [TileStrokeLayerCache] so each tile caches finished strokes and paints
/// only new segments incrementally while preserving transparent eraser cutouts
/// above the optional faint guide image.
class StrokeCanvas extends StatefulWidget {
  final List<RenderStroke> strokes;
  final RenderStroke? activeStroke;
  final int cacheEpoch;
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
    this.cacheEpoch = 0,
    this.guideAssetPath,
    this.rows = 1,
    this.cols = 1,
    this.row = 0,
    this.col = 0,
    this.showGuide = false,
    this.guideOpacity = 0.24,
  });

  @override
  State<StrokeCanvas> createState() => _StrokeCanvasState();
}

class _StrokeCanvasState extends State<StrokeCanvas> {
  final TileStrokeLayerCache _layerCache = TileStrokeLayerCache();

  @override
  void dispose() {
    _layerCache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
    return ColoredBox(
      color: Colors.white,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.showGuide && widget.guideAssetPath != null)
            IgnorePointer(
              child: Opacity(
                opacity: widget.guideOpacity,
                child: PictureTileView(
                  assetPath: widget.guideAssetPath!,
                  rows: widget.rows,
                  cols: widget.cols,
                  row: widget.row,
                  col: widget.col,
                ),
              ),
            ),
          RepaintBoundary(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final pxW = (constraints.maxWidth * dpr).ceil();
                final pxH = (constraints.maxHeight * dpr).ceil();
                if (constraints.maxWidth.isFinite &&
                    constraints.maxHeight.isFinite &&
                    pxW > 0 &&
                    pxH > 0) {
                  _layerCache.update(
                    strokes: widget.strokes,
                    width: pxW,
                    height: pxH,
                    cacheEpoch: widget.cacheEpoch,
                  );
                }
                return CustomPaint(
                  painter: _CachedTilePainter(
                    cachedImage: _layerCache.image,
                    cacheVersion: _layerCache.version,
                    activeStroke: widget.activeStroke,
                  ),
                  child: const SizedBox.expand(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CachedTilePainter extends CustomPainter {
  final ui.Image? cachedImage;
  final int cacheVersion;
  final RenderStroke? activeStroke;

  const _CachedTilePainter({
    required this.cachedImage,
    required this.cacheVersion,
    this.activeStroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final img = cachedImage;
    final active = activeStroke;
    final activeIsEraser =
        active != null && DrawingPalette.isEraser(active.color);

    if (activeIsEraser && img != null) {
      // Only use saveLayer while actively dragging the eraser (1 drawImage +
      // 1 activeStroke => still O(1)!).
      canvas.saveLayer(Offset.zero & size, Paint());
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.medium,
      );
      TileStrokePainter.drawStroke(canvas, size, active);
      canvas.restore();
      return;
    }

    if (img != null) {
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }

    if (active != null && !activeIsEraser) {
      TileStrokePainter.drawStroke(canvas, size, active);
    }
  }

  @override
  bool shouldRepaint(covariant _CachedTilePainter oldDelegate) {
    return oldDelegate.cacheVersion != cacheVersion ||
        oldDelegate.cachedImage != cachedImage ||
        oldDelegate.activeStroke != activeStroke;
  }
}

/// Isolated-layer painter retained for direct painting callers and tests.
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
      drawStroke(canvas, size, stroke);
    }
    final active = activeStroke;
    if (active != null) {
      drawStroke(canvas, size, active);
    }
    canvas.restore();
  }

  /// Draws a single [stroke] (fill spans, brush, or `BlendMode.clear` eraser)
  /// onto [canvas].
  static void drawStroke(Canvas canvas, Size size, RenderStroke stroke) {
    final decoded = stroke.decodedFill;
    if (decoded != null) {
      _drawFill(canvas, size, decoded, stroke.color);
      return;
    }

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

  static void _drawFill(
    Canvas canvas,
    Size size,
    DecodedFill decoded,
    String colorToken,
  ) {
    final cellW = size.width / decoded.gridSize;
    final cellH = size.height / decoded.gridSize;
    // Slight sub-pixel bleed (clamped inside tile bounds) closes anti-aliased
    // edge seams along drawn lines and between adjacent rows on fractional DPR.
    final bleedX = (cellW * 0.9).clamp(1.0, 2.5);
    final bleedY = (cellH * 0.9).clamp(1.0, 2.5);

    final paint = Paint()
      ..blendMode = BlendMode.srcOver
      ..color = DrawingPalette.colorForToken(colorToken)
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;

    for (final span in decoded.spans) {
      final left = (span.xStart * cellW - bleedX).clamp(0.0, size.width);
      final right = ((span.xEnd + 1) * cellW + bleedX).clamp(0.0, size.width);
      final top = (span.y * cellH - bleedY).clamp(0.0, size.height);
      final bottom = ((span.y + 1) * cellH + bleedY).clamp(0.0, size.height);
      if (right > left && bottom > top) {
        canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant TileStrokePainter oldDelegate) {
    return oldDelegate.strokes != strokes ||
        oldDelegate.activeStroke != activeStroke;
  }
}
