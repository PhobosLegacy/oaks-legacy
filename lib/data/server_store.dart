import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:oaks_legacy/data/api.dart';
import 'package:oaks_legacy/data/data_store.dart';
import 'package:oaks_legacy/data/key_value.dart';
import 'package:oaks_legacy/models/list_info.dart';
import 'package:oaks_legacy/models/preferences.dart';

/// What the merge would do with one device list.
class MergePlan {
  MergePlan.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        action = json['action'],
        into = json['into']?['name'],
        intoId = json['into']?['id'],
        reason = json['into']?['reason'],
        add = json['add'],
        update = json['update'],
        conflicts = json['conflicts'],
        unchanged = json['unchanged'];

  final String id;

  /// skip, merge or create.
  final String action;

  /// The account's list it goes into.
  final String? into;
  final String? intoId;
  final String? reason;
  final int add;
  final int update;
  final int conflicts;
  final int unchanged;
}

/// Keeps everything in the account. A copy of what was read last stays on the
/// device, so it can still be looked at offline.
class ServerStore implements DataStore {
  ServerStore(this._api, this._data, String userId)
      : _prefix = 'account:$userId:';

  final Api _api;
  final KeyValue _data;
  final String _prefix;
  final Map<String, OpenedList> _opened = {};

  /// True while the screens show the copy on this device.
  final ValueNotifier<bool> offline = ValueNotifier(false);

  Future<void> _keep(String key, Object? value) =>
      _data.run([], (_, writes) {
        writes['$_prefix$key'] = value == null ? null : jsonEncode(value);
      });

  /// Reads from the server, or the saved copy when it can't be reached.
  Future<dynamic> _read(String path, String key) async {
    try {
      final content = await _api.get(path);
      offline.value = false;
      // The copy is a convenience: a full disk must not stop the app.
      await _keep(key, content).catchError((_) {});
      return content;
    } on OfflineException {
      final copy = await _data.run(['$_prefix$key'], (values, _) => values);
      if (copy.isEmpty) rethrow;
      offline.value = true;
      return jsonDecode(copy.values.single);
    }
  }

  /// Runs a change, which always needs the server.
  Future<dynamic> _write(Future<dynamic> Function() send) async {
    try {
      final content = await send();
      offline.value = false;
      return content;
    } on OfflineException {
      offline.value = true;
      rethrow;
    }
  }

  @override
  Future<List<ListInfo>> lists() async => [
        for (final row in await _read('lists', 'lists')) ListInfo.fromJson(row)
      ];

  @override
  Future<OpenedList> open(String id, {int? revision}) async {
    final earlier = _opened[id];
    if (earlier != null && earlier.info.revision == revision) return earlier;
    final Map<String, dynamic> json = await _read('lists/$id', 'list:$id');
    return _opened[id] = (
      info: ListInfo.fromJson(json),
      entries: [for (final item in json['items']) compactEntry(item)]
    );
  }

  @override
  Future<ListInfo> create(ListInfo list) async => ListInfo.fromJson(
      await _write(() => _api.post('lists', list.toRequest())));

  @override
  Future<ListInfo> change(String id, int revision,
      {List<Entry> upsert = const [], List<String> remove = const []}) async {
    final Map<String, dynamic> row;
    try {
      row = await _write(() => _api.post('lists/$id/changes',
          {'revision': revision, 'upsert': upsert, 'remove': remove}));
    } on ApiException catch (error) {
      if (error.status == 409) throw ListChangedException();
      rethrow;
    }
    await _data.run(['${_prefix}list:$id'], (values, writes) {
      for (final MapEntry(:key, :value) in values.entries) {
        final Map<String, dynamic> copy = jsonDecode(value);
        // A copy that missed a change can't be brought up to date.
        writes[key] = copy['revision'] != revision
            ? null
            : jsonEncode({
                ...row,
                'items': applyChange(
                    (copy['items'] as List).cast(), upsert, remove)
              });
      }
    }).catchError((_) {});
    return ListInfo.fromJson(row);
  }

  @override
  Future<ListInfo> update(String id,
          {bool completed = false, int? seenCatalogVersion}) async =>
      ListInfo.fromJson(await _write(() => _api.patch('lists/$id', {
            if (completed) 'completed': true,
            if (seenCatalogVersion != null)
              'seen_catalog_version': seenCatalogVersion,
          })));

  @override
  Future<void> delete(String id) async {
    await _write(() => _api.delete('lists/$id'));
    await _keep('list:$id', null).catchError((_) {});
  }

  /// The first call on a new account also creates its personal lists, so it
  /// has to come before anything else.
  @override
  Future<Preferences> preferences() async =>
      Preferences.fromJson(await _read('me', 'me'));

  @override
  Future<void> savePreferences(Preferences preferences) async {
    final json = preferences.toJson();
    await _write(() => _api.patch('me', json));
    await _keep('me', json).catchError((_) {});
  }

  Future<void> sendMessage(String type, String body) =>
      _write(() => _api.post('messages', {'type': type, 'body': body}));

  /// Removes the copy from this device.
  Future<void> forget() => _data.deleteAll(_prefix);

  // ----------------------------------------------------------------- merge

  static const _timeout = Duration(minutes: 1);

  Map<String, dynamic> _device(List<OpenedList> lists,
          Map<String, String> into, Set<String> keepDevice,
          [List<String> trainerNames = const []]) =>
      {
        'lists': [
          for (final (:info, :entries) in lists)
            {
              ...info.toRequest(),
              'items': into[info.id] == 'skip' ? const [] : entries,
              if (into[info.id] != null) 'into': into[info.id],
              if (keepDevice.contains(info.id)) 'keep': 'device',
            }
        ],
        'trainer_names': trainerNames,
      };

  /// What merging [lists] would do. [into] holds a choice per list: "new",
  /// "skip" or an account list; without one the server suggests a match.
  Future<List<MergePlan>> previewMerge(List<OpenedList> lists,
      {Map<String, String> into = const {},
      Set<String> keepDevice = const {}}) async {
    final content = await _write(() => _api.post(
        'sync/preview', _device(lists, into, keepDevice),
        timeout: _timeout));
    return [
      for (final plan in content['lists']) MergePlan.fromJson(plan)
    ];
  }

  Future<void> merge(List<OpenedList> lists, List<String> trainerNames,
      {Map<String, String> into = const {},
      Set<String> keepDevice = const {}}) async {
    await _write(() => _api.post(
        'sync/apply', _device(lists, into, keepDevice, trainerNames),
        timeout: _timeout));
    await _data.deleteAll('${_prefix}list:');
  }

}
