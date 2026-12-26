// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Shared 8-colour preset palette, recent picked colour helper, 3 brush sizes,
/// and eraser token matching the server's `StrokeRules`.
abstract final class DrawingPalette {
  static const String eraserToken = 'eraser';
  static const int maxRecentColors = 5;

  static const List<({String hex, String label, Color color})> colors = [
    (hex: '#1A1714', label: 'Ink', color: Color(0xFF1A1714)),
    (hex: '#E85A46', label: 'Coral', color: Color(0xFFE85A46)),
    (hex: '#F59E0B', label: 'Marigold', color: Color(0xFFF59E0B)),
    (hex: '#10B981', label: 'Mint', color: Color(0xFF10B981)),
    (hex: '#2563EB', label: 'Cobalt', color: Color(0xFF2563EB)),
    (hex: '#9333EA', label: 'Grape', color: Color(0xFF9333EA)),
    (hex: '#EC4899', label: 'Pink', color: Color(0xFFEC4899)),
    (hex: '#92400E', label: 'Brown', color: Color(0xFF92400E)),
  ];

  /// 3 brush widths expressed as a fraction of tile width (fine, medium, bold).
  static const List<({double width, String label})> brushSizes = [
    (width: 0.012, label: 'Fine'),
    (width: 0.026, label: 'Medium'),
    (width: 0.052, label: 'Bold'),
  ];

  /// Returns true when [token] represents an eraser stroke.
  static bool isEraser(String token) =>
      token.trim().toLowerCase() == eraserToken;

  /// Converts a server colour token (`#RRGGBB`) into an opaque [Color].
  ///
  /// For eraser strokes, callers should use [isEraser] and paint with
  /// `BlendMode.clear` on an isolated layer so the guide underneath stays
  /// visible.
  static Color colorForToken(String token) {
    final normalized = token.trim();
    if (isEraser(normalized)) return Colors.transparent;
    final cleanHex = normalized.replaceFirst('#', '');
    if (cleanHex.length == 6) {
      final value = int.tryParse('FF$cleanHex', radix: 16);
      if (value != null) return Color(value);
    }
    return const Color(0xFF1A1714);
  }

  /// Prepends [hexColor] to [existing] (uppercase, deduplicated, capped at 5).
  static List<String> recordRecentColor(
    List<String> existing,
    String hexColor,
  ) {
    final normalized = hexColor.trim().toUpperCase();
    final updated = <String>[
      normalized,
      for (final c in existing)
        if (c.trim().toUpperCase() != normalized) c.trim().toUpperCase(),
    ];
    if (updated.length > maxRecentColors) {
      return updated.sublist(0, maxRecentColors);
    }
    return updated;
  }

  /// Clamps a raw local pointer coordinate into normalized `0..1` tile space.
  static ({double x, double y}) normalizePoint({
    required Offset localPosition,
    required Size size,
  }) {
    if (size.width <= 0 || size.height <= 0) return (x: 0.0, y: 0.0);
    final x = (localPosition.dx / size.width).clamp(0.0, 1.0);
    final y = (localPosition.dy / size.height).clamp(0.0, 1.0);
    return (x: x.toDouble(), y: y.toDouble());
  }
}
