import 'dart:convert';

import 'session_storage_backend.dart';
import 'session_storage_io.dart'
    if (dart.library.js_interop) 'session_storage_web.dart';

/// Role persisted in browser/local storage for refresh recovery.
enum SavedSessionRole { host, player }

/// Minimal session metadata persisted locally so refreshing a browser tab
/// restores the host or player screen. Never sent to other clients.
class SavedMosaicSession {
  final SavedSessionRole role;
  final String joinCode;
  final String token;
  final String? nickname;

  const SavedMosaicSession({
    required this.role,
    required this.joinCode,
    required this.token,
    this.nickname,
  });

  Map<String, dynamic> toJson() => {
    'role': role.name,
    'joinCode': joinCode,
    'token': token,
    if (nickname != null) 'nickname': nickname,
  };

  static SavedMosaicSession? fromJson(Object? decoded) {
    if (decoded is! Map<String, dynamic>) return null;
    final roleName = decoded['role'];
    final joinCode = decoded['joinCode'];
    final token = decoded['token'];
    final nickname = decoded['nickname'];

    if (roleName is! String || joinCode is! String || token is! String) {
      return null;
    }

    final cleanedCode = joinCode.trim().toUpperCase();
    final cleanedToken = token.trim();
    if (cleanedCode.isEmpty || cleanedToken.isEmpty) return null;

    final role = switch (roleName) {
      'host' => SavedSessionRole.host,
      'player' => SavedSessionRole.player,
      _ => null,
    };
    if (role == null) return null;

    return SavedMosaicSession(
      role: role,
      joinCode: cleanedCode,
      token: cleanedToken,
      nickname: nickname is String && nickname.trim().isNotEmpty
          ? nickname.trim()
          : null,
    );
  }
}

/// Manages session persistence for a single browser tab (web `sessionStorage`)
/// or app instance (`shared_preferences` on mobile/desktop).
class SessionStore {
  static const String storageKey = 'mosaic_active_session_v1';

  final SessionStorageBackend _backend;

  const SessionStore(this._backend);

  Future<SavedMosaicSession?> load() async {
    try {
      final raw = await _backend.read(storageKey);
      if (raw == null || raw.isEmpty) return null;
      final parsed = SavedMosaicSession.fromJson(jsonDecode(raw));
      if (parsed == null) {
        await _backend.delete(storageKey);
      }
      return parsed;
    } catch (_) {
      try {
        await _backend.delete(storageKey);
      } catch (_) {
        // Ignore cleanup failures.
      }
      return null;
    }
  }

  Future<void> saveHost({
    required String joinCode,
    required String hostToken,
  }) async {
    final session = SavedMosaicSession(
      role: SavedSessionRole.host,
      joinCode: joinCode.trim().toUpperCase(),
      token: hostToken.trim(),
    );
    await _backend.write(storageKey, jsonEncode(session.toJson()));
  }

  Future<void> savePlayer({
    required String joinCode,
    required String playerToken,
    required String nickname,
  }) async {
    final session = SavedMosaicSession(
      role: SavedSessionRole.player,
      joinCode: joinCode.trim().toUpperCase(),
      token: playerToken.trim(),
      nickname: nickname.trim(),
    );
    await _backend.write(storageKey, jsonEncode(session.toJson()));
  }

  Future<void> clear() async {
    try {
      await _backend.delete(storageKey);
    } catch (_) {
      // Ignore storage clear errors.
    }
  }
}

/// App-wide session storage facade backed by `sessionStorage` on web and
/// `shared_preferences` on mobile/desktop.
abstract final class SessionStorage {
  static SessionStore _defaultStore = SessionStore(
    createDefaultSessionStorageBackend(),
  );

  static Future<SavedMosaicSession?> load() => _defaultStore.load();

  static Future<void> saveHost({
    required String joinCode,
    required String hostToken,
  }) => _defaultStore.saveHost(joinCode: joinCode, hostToken: hostToken);

  static Future<void> savePlayer({
    required String joinCode,
    required String playerToken,
    required String nickname,
  }) => _defaultStore.savePlayer(
    joinCode: joinCode,
    playerToken: playerToken,
    nickname: nickname,
  );

  static Future<void> clear() => _defaultStore.clear();

  /// Replaces the backing store in tests if needed.
  static void setBackendForTest(SessionStorageBackend backend) {
    _defaultStore = SessionStore(backend);
  }
}
