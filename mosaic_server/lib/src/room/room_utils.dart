import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:serverpod/serverpod.dart';

/// Utilities for room join codes, secure tokens, validation, and QR base URLs.
abstract final class RoomUtils {
  /// Unambiguous uppercase alphabet (omits 0, O, 1, I).
  static const String joinCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const int joinCodeLength = 6;
  static const int maxNicknameLength = 24;
  static const int maxParticipantsPerRoom = 50;
  static const Duration roomTtl = Duration(hours: 24);
  static const String joinBaseUrlEnvVar = 'MOSAIC_JOIN_BASE_URL';

  static final Random _secureRandom = Random.secure();
  static final RegExp _joinCodePattern = RegExp(r'^[A-Z2-9]{6}$');
  static final RegExp _controlCharsPattern = RegExp(r'[\x00-\x1F\x7F]');

  /// Generates a random 6-character join code using a cryptographic RNG.
  static String generateJoinCode() {
    final buffer = StringBuffer();
    for (var i = 0; i < joinCodeLength; i++) {
      buffer.write(
        joinCodeAlphabet[_secureRandom.nextInt(joinCodeAlphabet.length)],
      );
    }
    return buffer.toString();
  }

  /// Generates a 256-bit cryptographically secure URL-safe token.
  static String generateToken() {
    final bytes = List<int>.generate(32, (_) => _secureRandom.nextInt(256));
    return base64UrlEncode(bytes);
  }

  /// Normalizes a user-supplied join code (trim + uppercase).
  static String normalizeJoinCode(String raw) => raw.trim().toUpperCase();

  /// Returns true when [normalizedCode] matches the expected join code format.
  static bool isValidJoinCode(String normalizedCode) =>
      _joinCodePattern.hasMatch(normalizedCode);

  /// Normalizes a nickname by trimming outer whitespace.
  static String normalizeNickname(String raw) => raw.trim();

  /// Validates a normalized nickname (1..24 chars, no control characters).
  static bool isValidNickname(String normalizedNickname) {
    if (normalizedNickname.isEmpty) return false;
    if (normalizedNickname.runes.length > maxNicknameLength) return false;
    if (_controlCharsPattern.hasMatch(normalizedNickname)) return false;
    return true;
  }

  /// Constant-time string comparison for host/player tokens.
  static bool constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    if (aBytes.length != bBytes.length) return false;
    var diff = 0;
    for (var i = 0; i < aBytes.length; i++) {
      diff |= aBytes[i] ^ bBytes[i];
    }
    return diff == 0;
  }

  /// Message Central channel name for live updates of a room lobby.
  static String roomChannel(String normalizedCode) => 'room:$normalizedCode';

  /// Resolves the configurable base URL used to build QR join links.
  ///
  /// Priority:
  /// 1. `MOSAIC_JOIN_BASE_URL` environment variable
  /// 2. Serverpod `webServer` public URL (`publicScheme://publicHost[:publicPort]`)
  static String resolveJoinBaseUrl(ServerConfig? webConfig) {
    final envOverride = Platform.environment[joinBaseUrlEnvVar]?.trim();
    if (envOverride != null && envOverride.isNotEmpty) {
      return _stripTrailingSlash(envOverride);
    }

    if (webConfig == null) {
      return 'http://localhost:8082';
    }

    final defaultPort =
        (webConfig.publicScheme == 'https' && webConfig.publicPort == 443) ||
        (webConfig.publicScheme == 'http' && webConfig.publicPort == 80);

    final uri = Uri(
      scheme: webConfig.publicScheme,
      host: webConfig.publicHost,
      port: defaultPort ? null : webConfig.publicPort,
    );
    return _stripTrailingSlash(uri.toString());
  }

  static String _stripTrailingSlash(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;
}
