import 'package:oaks_legacy/models/list_info.dart';
import 'package:oaks_legacy/models/preferences.dart';

/// Someone changed the list since this copy was read.
class ListChangedException implements Exception {
  @override
  String toString() => 'This list changed somewhere else. Open it again.';
}

typedef OpenedList = ({ListInfo info, List<Entry> entries});

/// Where trackers and lists are kept: on this device when logged out, on the
/// server when logged in. Screens use it the same way in both cases.
abstract class DataStore {
  /// Trackers in the order they were made, and the three personal lists.
  Future<List<ListInfo>> lists();

  /// With [revision], a copy from earlier that is still current will do.
  Future<OpenedList> open(String id, {int? revision});

  /// Creating the same list twice returns the first one.
  Future<ListInfo> create(ListInfo list);

  /// Adds or replaces [upsert] and deletes [remove]. Throws
  /// [ListChangedException] when [revision] is out of date.
  Future<ListInfo> change(String id, int revision,
      {List<Entry> upsert = const [], List<String> remove = const []});

  Future<ListInfo> update(String id,
      {bool completed = false, int? seenCatalogVersion});

  Future<void> delete(String id);

  Future<Preferences> preferences();

  Future<void> savePreferences(Preferences preferences);
}

/// [entries] after a change.
List<Entry> applyChange(
    List<Entry> entries, List<Entry> upsert, List<String> remove) {
  final changed = {for (final entry in entries) entry['id'] as String: entry}
    ..removeWhere((id, _) => remove.contains(id));
  for (final entry in upsert) {
    changed[entry['id']] = entry;
  }
  return changed.values.toList();
}
