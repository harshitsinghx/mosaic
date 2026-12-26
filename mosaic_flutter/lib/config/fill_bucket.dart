import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:mosaic_client/mosaic_client.dart';

import 'drawing_palette.dart';

/// One horizontal run of filled cells on the fixed [FillBucket.gridSize] grid.
typedef FillSpan = ({int y, int xStart, int xEnd});

/// Decoded compact row-span fill ready for direct canvas painting.
class DecodedFill {
  final int gridSize;
  final List<FillSpan> spans;

  const DecodedFill({required this.gridSize, required this.spans});
}

/// Pure-Dart, isolate-safe snapshot of a stroke or prior fill.
class FillStrokeSnapshot {
  final String color;
  final double width;
  final List<({double x, double y})> points;
  final String? fillData;

  const FillStrokeSnapshot({
    required this.color,
    required this.width,
    required this.points,
    this.fillData,
  });

  factory FillStrokeSnapshot.fromPublic(PublicStroke stroke) =>
      FillStrokeSnapshot(
        color: stroke.color,
        width: stroke.width,
        points: [for (final p in stroke.points) (x: p.x, y: p.y)],
        fillData: stroke.fillData,
      );
}

/// Fixed-grid (`128 × 128`) screen-size-independent flood fill engine and
/// compact row-span codec (`"128:y,xStart,xEnd;..."`).
///
/// Rasterizes ONLY drawn strokes, erasers, and prior fills — never the faint
/// guide picture — so fill boundaries always match what the player drew.
abstract final class FillBucket {
  static const int gridSize = 128;
  static const int maxSpans = 4096;
  static const int maxEncodedLength = 32768;

  /// Computes a compact row-span fill asynchronously (uses an isolate on
  /// mobile/desktop; executes cleanly on the next microtask on web where the
  /// fixed 128×128 BFS completes in ~1–2 ms).
  static Future<String?> computeFillAsync({
    required List<FillStrokeSnapshot> strokes,
    required double seedX,
    required double seedY,
    required String fillHexColor,
  }) {
    final normalizedColor = fillHexColor.trim().toUpperCase();
    if (kIsWeb) {
      return Future.microtask(
        () => computeFill(
          strokes: strokes,
          seedX: seedX,
          seedY: seedY,
          fillHexColor: normalizedColor,
        ),
      );
    }
    return Isolate.run(
      () => computeFill(
        strokes: strokes,
        seedX: seedX,
        seedY: seedY,
        fillHexColor: normalizedColor,
      ),
    );
  }

  /// Synchronous fixed-grid flood fill returning compact row-span encoding, or
  /// `null` when the tapped region is already filled with [fillHexColor] or
  /// cannot be encoded within server limits.
  static String? computeFill({
    required List<FillStrokeSnapshot> strokes,
    required double seedX,
    required double seedY,
    required String fillHexColor,
    int size = gridSize,
  }) {
    final replacementArgb = _parseOpaqueHexArgb(fillHexColor);
    if (replacementArgb == null) return null;

    final total = size * size;
    final grid = Uint32List(total);

    // 1) Rasterize ONLY drawn items (never the faint guide image).
    for (final stroke in strokes) {
      if (stroke.fillData != null) {
        final decoded = decodeSpans(stroke.fillData!);
        if (decoded == null) continue;
        final argb = _parseOpaqueHexArgb(stroke.color);
        if (argb == null) continue;
        _paintDecodedFill(grid, size, decoded, argb);
      } else {
        final isEraser = DrawingPalette.isEraser(stroke.color);
        final argb = isEraser ? 0 : (_parseOpaqueHexArgb(stroke.color) ?? 0);
        _paintStroke(grid, size, stroke, argb);
      }
    }

    // 2) Map normalized tap point (0..1) into fixed grid coordinates.
    final startX = (seedX.clamp(0.0, 1.0) * size).floor().clamp(0, size - 1);
    final startY = (seedY.clamp(0.0, 1.0) * size).floor().clamp(0, size - 1);
    final startIdx = startY * size + startX;
    final targetArgb = grid[startIdx];

    if (targetArgb == replacementArgb) return null;

    // 3) Iterative 4-connected BFS (prevents leaking diagonally through thin
    //    pencil lines and avoids recursion stack overflow).
    final mask = Uint8List(total);
    final queue = Int32List(total);
    var head = 0;
    var tail = 0;
    mask[startIdx] = 1;
    queue[tail++] = startIdx;

    while (head < tail) {
      final idx = queue[head++];
      final x = idx % size;
      final y = idx ~/ size;

      if (x > 0) {
        final n = idx - 1;
        if (mask[n] == 0 && grid[n] == targetArgb) {
          mask[n] = 1;
          queue[tail++] = n;
        }
      }
      if (x + 1 < size) {
        final n = idx + 1;
        if (mask[n] == 0 && grid[n] == targetArgb) {
          mask[n] = 1;
          queue[tail++] = n;
        }
      }
      if (y > 0) {
        final n = idx - size;
        if (mask[n] == 0 && grid[n] == targetArgb) {
          mask[n] = 1;
          queue[tail++] = n;
        }
      }
      if (y + 1 < size) {
        final n = idx + size;
        if (mask[n] == 0 && grid[n] == targetArgb) {
          mask[n] = 1;
          queue[tail++] = n;
        }
      }
    }

    if (tail == 0) return null;

    return encodeSpans(mask, size);
  }

  /// Encodes a binary [mask] of `size × size` into `"size:y,xStart,xEnd;..."`.
  static String? encodeSpans(Uint8List mask, int size) {
    final buf = StringBuffer('$size:');
    var spanCount = 0;

    for (var y = 0; y < size; y++) {
      final rowOffset = y * size;
      var x = 0;
      while (x < size) {
        if (mask[rowOffset + x] == 0) {
          x++;
          continue;
        }
        final xStart = x;
        while (x < size && mask[rowOffset + x] != 0) {
          x++;
        }
        final xEnd = x - 1;
        if (spanCount > 0) buf.write(';');
        buf.write('$y,$xStart,$xEnd');
        spanCount++;
        if (spanCount > maxSpans || buf.length > maxEncodedLength) {
          return null;
        }
      }
    }

    return spanCount == 0 ? null : buf.toString();
  }

  /// Decodes `"size:y,xStart,xEnd;..."` into typed [FillSpan] records.
  static DecodedFill? decodeSpans(String raw) {
    final colonIdx = raw.indexOf(':');
    if (colonIdx <= 0 || colonIdx + 1 >= raw.length) return null;
    final gridSizeParsed = int.tryParse(raw.substring(0, colonIdx));
    if (gridSizeParsed == null || gridSizeParsed <= 0) return null;

    final spans = <FillSpan>[];
    final body = raw.substring(colonIdx + 1);
    for (final token in body.split(';')) {
      final parts = token.split(',');
      if (parts.length != 3) return null;
      final y = int.tryParse(parts[0]);
      final xStart = int.tryParse(parts[1]);
      final xEnd = int.tryParse(parts[2]);
      if (y == null || xStart == null || xEnd == null) return null;
      if (y < 0 ||
          y >= gridSizeParsed ||
          xStart < 0 ||
          xEnd >= gridSizeParsed ||
          xStart > xEnd) {
        return null;
      }
      spans.add((y: y, xStart: xStart, xEnd: xEnd));
    }

    return DecodedFill(gridSize: gridSizeParsed, spans: spans);
  }

  static void _paintDecodedFill(
    Uint32List grid,
    int targetSize,
    DecodedFill decoded,
    int argb,
  ) {
    final scale = targetSize / decoded.gridSize;
    for (final span in decoded.spans) {
      final y0 = (span.y * scale).floor().clamp(0, targetSize - 1);
      final y1 = ((span.y + 1) * scale).ceil().clamp(y0 + 1, targetSize);
      final x0 = (span.xStart * scale).floor().clamp(0, targetSize - 1);
      final x1 = ((span.xEnd + 1) * scale).ceil().clamp(x0 + 1, targetSize);
      for (var y = y0; y < y1; y++) {
        final row = y * targetSize;
        for (var x = x0; x < x1; x++) {
          grid[row + x] = argb;
        }
      }
    }
  }

  static void _paintStroke(
    Uint32List grid,
    int size,
    FillStrokeSnapshot stroke,
    int argb,
  ) {
    final pts = stroke.points;
    if (pts.isEmpty) return;

    // Match visual brush radius (clamped >= 1.0 cell so even thin strokes
    // form watertight boundaries on the 128×128 grid).
    final radius = math.max(1.0, (stroke.width * size) / 2.0);
    if (pts.length == 1) {
      _stampDisc(grid, size, pts[0].x * size, pts[0].y * size, radius, argb);
      return;
    }

    for (var i = 0; i < pts.length - 1; i++) {
      final ax = pts[i].x * size;
      final ay = pts[i].y * size;
      final bx = pts[i + 1].x * size;
      final by = pts[i + 1].y * size;
      final dist = math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));
      final steps = math.max(1, (dist / math.max(0.5, radius * 0.5)).ceil());
      for (var s = 0; s <= steps; s++) {
        final t = s / steps;
        _stampDisc(
          grid,
          size,
          ax + (bx - ax) * t,
          ay + (by - ay) * t,
          radius,
          argb,
        );
      }
    }
  }

  static void _stampDisc(
    Uint32List grid,
    int size,
    double cx,
    double cy,
    double radius,
    int argb,
  ) {
    final r2 = radius * radius;
    final x0 = (cx - radius).floor().clamp(0, size - 1);
    final x1 = (cx + radius).ceil().clamp(0, size - 1);
    final y0 = (cy - radius).floor().clamp(0, size - 1);
    final y1 = (cy + radius).ceil().clamp(0, size - 1);
    for (var y = y0; y <= y1; y++) {
      final dy = (y + 0.5) - cy;
      final row = y * size;
      for (var x = x0; x <= x1; x++) {
        final dx = (x + 0.5) - cx;
        if (dx * dx + dy * dy <= r2) {
          grid[row + x] = argb;
        }
      }
    }
  }

  static int? _parseOpaqueHexArgb(String raw) {
    final cleaned = raw.trim().toUpperCase();
    if (!RegExp(r'^#[0-9A-F]{6}$').hasMatch(cleaned)) return null;
    final rgb = int.tryParse(cleaned.substring(1), radix: 16);
    if (rgb == null) return null;
    return 0xFF000000 | rgb;
  }
}
