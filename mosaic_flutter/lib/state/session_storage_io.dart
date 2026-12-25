import 'package:shared_preferences/shared_preferences.dart';

import 'session_storage_backend.dart';

/// Mobile/desktop backend backed by `shared_preferences`.
class _PrefsSessionStorageBackend implements SessionStorageBackend {
  @override
  Future<String?> read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> write(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  @override
  Future<void> delete(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}

SessionStorageBackend createDefaultSessionStorageBackend() =>
    _PrefsSessionStorageBackend();
