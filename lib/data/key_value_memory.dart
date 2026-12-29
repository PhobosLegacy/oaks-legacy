import 'package:oaks_legacy/data/key_value.dart';

class DeviceKeyValue implements KeyValue {
  final Map<String, String> _data = {};

  @override
  Future<T> run<T>(
      Iterable<String> keys,
      T Function(Map<String, String> values, Map<String, String?> writes)
          body) async {
    final writes = <String, String?>{};
    final result = body({
      for (final key in keys)
        if (_data[key] != null) key: _data[key]!
    }, writes);
    writes.forEach((key, value) =>
        value == null ? _data.remove(key) : _data[key] = value);
    return result;
  }

  @override
  Future<Map<String, String>> all(String prefix) async => {
        for (final entry in _data.entries)
          if (entry.key.startsWith(prefix)) entry.key: entry.value
      };

  @override
  Future<void> deleteAll(String prefix) async =>
      _data.removeWhere((key, _) => key.startsWith(prefix));

  @override
  Future<void> keep() async {}
}
