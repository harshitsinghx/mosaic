// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Bold "Warm Paper Studio" visual tokens for Mosaic.
abstract final class MosaicColors {
  static const Color canvas = Color(0xFFFAF5EA);
  static const Color canvasDeep = Color(0xFFF2EAD8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceTint = Color(0xFFFFFBF2);
  static const Color ink = Color(0xFF1A1714);
  static const Color inkSoft = Color(0xFF57534E);
  static const Color inkMuted = Color(0xFF8A8178);
  static const Color divider = Color(0xFFE4DCCB);

  // Confident mosaic tile accents.
  static const Color coral = Color(0xFFE85A46);
  static const Color coralDeep = Color(0xFFC93E2B);
  static const Color cobalt = Color(0xFF2563EB);
  static const Color cobaltDeep = Color(0xFF1D4ED8);
  static const Color marigold = Color(0xFFF59E0B);
  static const Color marigoldSoft = Color(0xFFFEF3C7);
  static const Color mint = Color(0xFF10B981);
  static const Color mintSoft = Color(0xFFD1FAE5);
  static const Color errorSoft = Color(0xFFFEE2E2);
  static const Color errorInk = Color(0xFF991B1B);

  static const List<Color> playerTiles = [
    Color(0xFFE85A46), // Coral
    Color(0xFF2563EB), // Cobalt
    Color(0xFF0D9488), // Teal
    Color(0xFFD97706), // Amber
    Color(0xFFC026D3), // Berry
    Color(0xFF4F46E5), // Indigo
    Color(0xFFEA580C), // Tangerine
    Color(0xFF059669), // Emerald
    Color(0xFFDB2777), // Rose
    Color(0xFF0284C7), // Sky
  ];

  /// Returns a deterministic vibrant tile color for a player's nickname/id.
  static Color tileColorFor(String seed) {
    var hash = 0;
    for (final codeUnit in seed.codeUnits) {
      hash = (hash * 31 + codeUnit) & 0x7FFFFFFF;
    }
    return playerTiles[hash % playerTiles.length];
  }
}

/// Builds the custom Mosaic theme using expressive display + clean body fonts.
ThemeData buildMosaicTheme() {
  final baseText = GoogleFonts.dmSansTextTheme();
  final displayFont = GoogleFonts.bricolageGrotesqueTextTheme();

  final colorScheme = ColorScheme.fromSeed(
    seedColor: MosaicColors.coral,
    brightness: Brightness.light,
    surface: MosaicColors.surface,
    primary: MosaicColors.coral,
    secondary: MosaicColors.cobalt,
    tertiary: MosaicColors.marigold,
    onSurface: MosaicColors.ink,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: MosaicColors.canvas,
    textTheme: baseText.copyWith(
      displayLarge: displayFont.displayLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1.5,
        color: MosaicColors.ink,
      ),
      displayMedium: displayFont.displayMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1.0,
        color: MosaicColors.ink,
      ),
      headlineLarge: displayFont.headlineLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        color: MosaicColors.ink,
      ),
      headlineMedium: displayFont.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: MosaicColors.ink,
      ),
      titleLarge: displayFont.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: MosaicColors.ink,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: MosaicColors.ink,
      ),
      bodyLarge: baseText.bodyLarge?.copyWith(
        color: MosaicColors.ink,
      ),
      bodyMedium: baseText.bodyMedium?.copyWith(
        color: MosaicColors.inkSoft,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: MosaicColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: MosaicColors.ink, width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: MosaicColors.ink, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: MosaicColors.cobalt, width: 2.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: MosaicColors.coralDeep, width: 2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: MosaicColors.coralDeep, width: 2.5),
      ),
      hintStyle: baseText.bodyLarge?.copyWith(color: MosaicColors.inkMuted),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: MosaicColors.ink,
      contentTextStyle: baseText.bodyMedium?.copyWith(
        color: MosaicColors.surface,
        fontWeight: FontWeight.w600,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

TextStyle monoCodeStyle({
  required double fontSize,
  double letterSpacing = 6,
  Color color = MosaicColors.ink,
  FontWeight fontWeight = FontWeight.w800,
}) {
  return GoogleFonts.jetBrainsMono(
    fontSize: fontSize,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    color: color,
  );
}
