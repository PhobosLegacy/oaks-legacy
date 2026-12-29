import 'package:oaks_legacy/data/key_value_memory.dart'
    if (dart.library.js_interop) 'package:oaks_legacy/data/key_value_web.dart'
    as platform;

/// Small text storage on this device: IndexedDB in a browser, memory in tests.
abstract class KeyValue {
  factory KeyValue() = platform.DeviceKeyValue;

  /// Reads [keys], then writes whatever [body] puts in `writes` (null
  /// deletes). Nothing else can change those keys in between, not even
  /// another tab, and either every write is saved or none is.
  Future<T> run<T>(
      Iterable<String> keys,
      T Function(Map<String, String> values, Map<String, String?> writes)
          body);

  /// Every entry whose key starts with [prefix].
  Future<Map<String, String>> all(String prefix);

  Future<void> deleteAll(String prefix);

  /// Asks the browser not to clear this data to free up space.
  Future<void> keep();
}
