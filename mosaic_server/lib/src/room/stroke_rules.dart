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

  static final RegExp _idPattern = RegExp(r'^[A-Za-z0-9._:-]+$');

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

    return null;
  }

  /// Message Central channel for live drawing events in a room.
  static String drawChannel(String normalizedCode) => 'draw:$normalizedCode';
}
