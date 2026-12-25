import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:serverpod_flutter/serverpod_flutter.dart';

/// Runtime configuration for Mosaic (API endpoint + configurable QR join base URL).
class AppConfig {
  final String apiUrl;
  final String joinBaseUrl;

  const AppConfig({
    required this.apiUrl,
    required this.joinBaseUrl,
  });

  /// Builds the full QR/share URL that opens the web app with [joinCode] filled in.
  Uri buildJoinUri(String joinCode, {String? serverJoinBaseUrl}) {
    final base = _resolveJoinBaseUrl(
      preferred: serverJoinBaseUrl ?? joinBaseUrl,
    );
    final baseUri = Uri.parse(base);
    final normalizedPath = baseUri.path.endsWith('/')
        ? baseUri.path
        : '${baseUri.path}/';
    return baseUri.replace(
      path: normalizedPath,
      queryParameters: {'code': joinCode.trim().toUpperCase()},
    );
  }

  /// Loads config from `--dart-define` overrides, `assets/config.json`, and
  /// sensible web/local fallbacks. No secrets are stored here.
  static Future<AppConfig> load() async {
    final resolvedApiUrl = await getServerUrl();

    const envJoinBaseUrl = String.fromEnvironment('JOIN_BASE_URL');
    String? assetJoinBaseUrl;

    try {
      final rawJson = await rootBundle.loadString('assets/config.json');
      final decoded = jsonDecode(rawJson);
      if (decoded is Map<String, dynamic>) {
        final raw = decoded['joinBaseUrl'];
        if (raw is String && raw.trim().isNotEmpty) {
          assetJoinBaseUrl = raw.trim();
        }
      }
    } catch (_) {
      // Fall back to env/origin defaults when config.json cannot be read.
    }

    final resolvedJoinBaseUrl = _resolveJoinBaseUrl(
      preferred: envJoinBaseUrl.trim().isNotEmpty
          ? envJoinBaseUrl.trim()
          : assetJoinBaseUrl,
    );

    return AppConfig(
      apiUrl: resolvedApiUrl,
      joinBaseUrl: resolvedJoinBaseUrl,
    );
  }

  /// Parses a room join code from the current browser URL (supports
  /// `/?code=ABC123`, `/join?code=ABC123`, and `/#/join?code=ABC123`).
  static String? readInitialJoinCode([Uri? uri]) {
    final source = uri ?? Uri.base;
    final fromQuery = source.queryParameters['code'];
    if (fromQuery != null && fromQuery.trim().isNotEmpty) {
      return _sanitizeCode(fromQuery);
    }

    if (source.fragment.isNotEmpty) {
      final frag = source.fragment.startsWith('/')
          ? source.fragment
          : '/${source.fragment}';
      final fragUri = Uri.tryParse(frag);
      final fromFrag = fragUri?.queryParameters['code'];
      if (fromFrag != null && fromFrag.trim().isNotEmpty) {
        return _sanitizeCode(fromFrag);
      }
    }

    final segments = source.pathSegments;
    if (segments.length >= 2 && segments[0].toLowerCase() == 'join') {
      final fromPath = segments[1];
      if (fromPath.trim().isNotEmpty) {
        return _sanitizeCode(fromPath);
      }
    }

    return null;
  }

  static String _sanitizeCode(String raw) =>
      raw.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z2-9]'), '');

  static String _resolveJoinBaseUrl({String? preferred}) {
    final cleaned = preferred?.trim();
    if (cleaned != null && cleaned.isNotEmpty) {
      final stripped = _stripTrailingSlash(cleaned);
      // On web, if config still points to localhost while the host opened the
      // app via a LAN IP or deployed domain, mirror the active origin so QR
      // codes scanned on phones work automatically.
      if (kIsWeb) {
        final parsed = Uri.tryParse(stripped);
        final active = Uri.base;
        final isConfigLocal =
            parsed != null &&
            (parsed.host == 'localhost' || parsed.host == '127.0.0.1');
        final isActiveLocal =
            active.host == 'localhost' || active.host == '127.0.0.1';
        if (isConfigLocal && active.hasAuthority && !isActiveLocal) {
          return _stripTrailingSlash(active.origin);
        }
      }
      return stripped;
    }

    if (kIsWeb && Uri.base.hasAuthority) {
      return _stripTrailingSlash(Uri.base.origin);
    }

    return 'http://localhost:8082';
  }

  static String _stripTrailingSlash(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;
}
