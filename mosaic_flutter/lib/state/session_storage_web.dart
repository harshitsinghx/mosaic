import 'package:web/web.dart' as web;

import 'session_storage_backend.dart';

/// Web backend backed by `window.sessionStorage`, isolated per browser tab.
///
/// Survives page refreshes inside the same tab without overwriting other tabs.
class _WebSessionStorageBackend implements SessionStorageBackend {
  @override
  Future<String?> read(String key) async {
    return web.window.sessionStorage.getItem(key);
  }

  @override
  Future<void> write(String key, String value) async {
    web.window.sessionStorage.setItem(key, value);
  }

  @override
  Future<void> delete(String key) async {
    web.window.sessionStorage.removeItem(key);
  }
}

SessionStorageBackend createDefaultSessionStorageBackend() =>
    _WebSessionStorageBackend();
