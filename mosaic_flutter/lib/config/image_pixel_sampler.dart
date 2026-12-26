import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// Raw RGBA pixel buffer decoded directly from an original asset picture so
/// eyedropper taps always read true source colours (never the faded guide).
class DecodedPicturePixels {
  final Uint8List rgba;
  final int width;
  final int height;

  const DecodedPicturePixels({
    required this.rgba,
    required this.width,
    required this.height,
  });

  /// Samples the opaque `#RRGGBB` pixel inside tile `(row, col)` of a
  /// `rows × cols` grid at normalized tile coordinates `(localX, localY)`.
  String sampleTileHex({
    required int rows,
    required int cols,
    required int row,
    required int col,
    required double localX,
    required double localY,
  }) {
    return ImagePixelSampler.sampleNormalizedHex(
      rgba: rgba,
      width: width,
      height: height,
      rows: rows,
      cols: cols,
      row: row,
      col: col,
      localX: localX,
      localY: localY,
    );
  }
}

/// Pure `dart:ui` asset decoder and tile-coordinate-to-pixel mapper.
abstract final class ImagePixelSampler {
  static final Map<String, DecodedPicturePixels> _cache = {};

  /// Loads and caches the raw RGBA pixels of the original asset at [assetPath].
  static Future<DecodedPicturePixels> loadAsset(String assetPath) async {
    final cached = _cache[assetPath];
    if (cached != null) return cached;

    final assetData = await rootBundle.load(assetPath);
    final bytes = assetData.buffer.asUint8List(
      assetData.offsetInBytes,
      assetData.lengthInBytes,
    );
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final byteData = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (byteData == null) {
        throw StateError('Failed to read pixel bytes for $assetPath.');
      }
      final decoded = DecodedPicturePixels(
        rgba: byteData.buffer.asUint8List(),
        width: image.width,
        height: image.height,
      );
      _cache[assetPath] = decoded;
      return decoded;
    } finally {
      image.dispose();
      codec.dispose();
    }
  }

  /// Maps normalized tile coordinates `(localX, localY)` in `0..1` for tile
  /// `(row, col)` of a `rows × cols` grid to the exact opaque `#RRGGBB` pixel
  /// in a full-image `rgba` buffer.
  static String sampleNormalizedHex({
    required Uint8List rgba,
    required int width,
    required int height,
    required int rows,
    required int cols,
    required int row,
    required int col,
    required double localX,
    required double localY,
  }) {
    final clampedX = localX.clamp(0.0, 1.0);
    final clampedY = localY.clamp(0.0, 1.0);
    final safeRows = rows < 1 ? 1 : rows;
    final safeCols = cols < 1 ? 1 : cols;

    final fullX = (col + clampedX) / safeCols;
    final fullY = (row + clampedY) / safeRows;

    final px = (fullX * width).floor().clamp(0, width - 1);
    final py = (fullY * height).floor().clamp(0, height - 1);

    final offset = (py * width + px) * 4;
    final r = rgba[offset];
    final g = rgba[offset + 1];
    final b = rgba[offset + 2];

    String hex2(int value) => value.toRadixString(16).padLeft(2, '0');
    return '#${hex2(r)}${hex2(g)}${hex2(b)}'.toUpperCase();
  }
}
