/// Storage backend used by [SessionStorage] to persist the active room session.
abstract class SessionStorageBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Simple in-memory backend useful for unit tests (e.g. simulating two tabs).
class InMemorySessionStorageBackend implements SessionStorageBackend {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}
