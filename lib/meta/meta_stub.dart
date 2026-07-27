// In-memory persistence stub for non-web platforms (tests, desktop).
final Map<String, String> _store = {};

String? read(String key) => _store[key];
void write(String key, String value) => _store[key] = value;
