import '../generated/protocol.dart';

/// Shared palette, brush-size, and payload validation rules for live drawing.
abstract final class StrokeRules {
  static const String eraserColor = 'eraser';

  /// Default 8-colour presets matching the Flutter drawing toolbar.
  static const List<String> allowedColors = [
    '#1A1714',
    '#E85A46',
    '#F59E0B',
    '#10B981',
    '#2563EB',
    '#9333EA',
    '#EC4899',
    '#92400E',
  ];

  /// Strict opaque 6-digit hex colour format (`#RRGGBB`, uppercase).
  static final RegExp opaqueHexColorPattern = RegExp(r'^#[0-9A-F]{6}$');

  /// Allowed normalized brush widths (fraction of tile width: fine, medium, bold).
  static const List<double> allowedWidths = [0.012, 0.026, 0.052];
  static const double _widthTolerance = 0.0005;

  static const int maxPointsPerStroke = 250;
  static const int maxClientStrokeIdLength = 64;
  static const int maxGestureIdLength = 64;

  static const int fillGridSize = 128;
  static const int maxFillSpans = 4096;
  static const int maxFillDataLength = 32768;

  static final RegExp _idPattern = RegExp(r'^[A-Za-z0-9._:-]+$');
  static final RegExp _uintPattern = RegExp(r'^\d+$');

  /// Normalizes a stroke color token (`eraser` stays lowercase, hex uppercase).
  static String normalizeColor(String raw) {
    final trimmed = raw.trim();
    if (trimmed.toLowerCase() == eraserColor) return eraserColor;
    return trimmed.toUpperCase();
  }

  /// Returns true when [raw] is either `eraser` or a strict opaque `#RRGGBB`
  /// colour (rejecting `#RGB`, `#RRGGBBAA`, missing `#`, named colours, etc.).
  static bool isValidColorToken(String raw) {
    final normalized = normalizeColor(raw);
    return normalized == eraserColor ||
        opaqueHexColorPattern.hasMatch(normalized);
  }

  /// Validates a `gestureId` (non-empty, ≤64 chars, safe ASCII characters).
  static bool isValidGestureId(String raw) {
    final trimmed = raw.trim();
    return trimmed.isNotEmpty &&
        trimmed.length <= maxGestureIdLength &&
        _idPattern.hasMatch(trimmed);
  }

  /// Validates [input] and returns a clean error message, or `null` if valid.
  static String? validate(StrokeInput input) {
    if (!isValidGestureId(input.gestureId)) {
      return 'Invalid gesture identifier.';
    }

    final strokeId = input.clientStrokeId.trim();
    if (strokeId.isEmpty || strokeId.length > maxClientStrokeIdLength) {
      return 'Invalid stroke identifier.';
    }
    if (!_idPattern.hasMatch(strokeId)) {
      return 'Stroke identifier contains unsupported characters.';
    }

    if (!isValidColorToken(input.color)) {
      return 'Brush colour must be #RRGGBB or eraser.';
    }

    if (!input.width.isFinite) {
      return 'Brush size must be a finite number.';
    }
    final isValidWidth = allowedWidths.any(
      (allowed) => (input.width - allowed).abs() <= _widthTolerance,
    );
    if (!isValidWidth) {
      return 'Selected brush size is not allowed.';
    }

    if (input.points.isEmpty) {
      return 'Stroke must contain at least one point.';
    }
    if (input.points.length > maxPointsPerStroke) {
      return 'Stroke exceeds the maximum of $maxPointsPerStroke points.';
    }

    for (final point in input.points) {
      if (!point.x.isFinite || !point.y.isFinite) {
        return 'Stroke coordinates must be finite numbers.';
      }
      if (point.x < 0.0 || point.x > 1.0 || point.y < 0.0 || point.y > 1.0) {
        return 'Stroke coordinates must stay within 0..1.';
      }
    }

    final fillData = input.fillData;
    if (fillData != null) {
      if (normalizeColor(input.color) == eraserColor) {
        return 'Fill colour must be an opaque #RRGGBB colour.';
      }
      if (input.points.length != 1) {
        return 'Fill bucket must include exactly one tap coordinate.';
      }
      final fillError = validateFillData(fillData);
      if (fillError != null) return fillError;
    }

    return null;
  }

  /// Strictly validates compact row-span fill encoding: `<grid>:y,x1,x2;...`.
  static String? validateFillData(String raw) {
    if (raw.isEmpty || raw.length > maxFillDataLength) {
      return 'Fill data exceeds the allowed size limit.';
    }
    final colonIdx = raw.indexOf(':');
    if (colonIdx <= 0 || colonIdx + 1 >= raw.length) {
      return 'Fill data format is invalid.';
    }
    final gridToken = raw.substring(0, colonIdx);
    if (!_uintPattern.hasMatch(gridToken)) {
      return 'Fill grid size must be a positive integer.';
    }
    final gridSize = int.tryParse(gridToken);
    if (gridSize != fillGridSize) {
      return 'Fill grid size must be $fillGridSize.';
    }

    final body = raw.substring(colonIdx + 1);
    final spans = body.split(';');
    if (spans.isEmpty || spans.length > maxFillSpans) {
      return 'Fill contains too many row spans.';
    }

    for (final span in spans) {
      final parts = span.split(',');
      if (parts.length != 3) {
        return 'Fill row span format is invalid.';
      }
      if (!_uintPattern.hasMatch(parts[0]) ||
          !_uintPattern.hasMatch(parts[1]) ||
          !_uintPattern.hasMatch(parts[2])) {
        return 'Fill row span coordinates must be unsigned integers.';
      }
      final y = int.tryParse(parts[0]);
      final xStart = int.tryParse(parts[1]);
      final xEnd = int.tryParse(parts[2]);
      if (y == null || xStart == null || xEnd == null) {
        return 'Fill row span coordinates are invalid.';
      }
      if (y < 0 || y >= fillGridSize) {
        return 'Fill row index out of range.';
      }
      if (xStart < 0 || xEnd >= fillGridSize || xStart > xEnd) {
        return 'Fill column span out of range.';
      }
    }

    return null;
  }

  /// Message Central channel for live drawing events in a room.
  static String drawChannel(String normalizedCode) => 'draw:$normalizedCode';
}
