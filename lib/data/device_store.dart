import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/data/data_store.dart';
import 'package:oaks_legacy/data/key_value.dart';
import 'package:oaks_legacy/models/list_info.dart';
import 'package:oaks_legacy/models/preferences.dart';
import 'package:uuid/uuid.dart';

/// Keeps everything on this device, for people who aren't logged in.
class DeviceStore implements DataStore {
  DeviceStore(this._data);

  final KeyValue _data;
  Future<void>? _ready;

  static const _personal = 'device:personal';
  static const _preferences = 'device:preferences';
  static const _infos = 'device:info:';
  static String _info(String id) => '$_infos$id';
  static String _items(String id) => 'device:items:$id';

  /// Makes the three personal lists the first time.
  Future<void> _prepare() async {
    try {
      await (_ready ??= _makePersonal());
    } catch (_) {
      _ready = null;
      rethrow;
    }
  }

  Future<void> _makePersonal() => _data.run([_personal], (values, writes) {
        if (values[_personal] != null) return;
        final now = DateTime.now();
        final ids = <String>[];
        for (final kind in ListKind.personal) {
          final list = ListInfo(
              id: const Uuid().v4(),
              kind: kind,
              name: kind.label,
              createdAt: now);
          ids.add(list.id);
          writes[_info(list.id)] = jsonEncode(list.toJson());
        }
        writes[_personal] = jsonEncode(ids);
      });

  static List<Entry> _entries(String? text) => text == null
      ? []
      : (jsonDecode(text) as List).cast<Map<String, dynamic>>();

  /// Numbers for the list, the way the server counts them: a tracker counts
  /// only Pokémon still in its dex.
  static ListInfo _count(ListInfo list, List<Entry> entries) {
    final catalog = Catalog.current;
    final caught = entries.where((entry) =>
        entry['captured'] == true &&
        (list.kind != ListKind.tracker ||
            catalog.isInDex(entry['form'], list.game!, list.dex!)));
    return list.copyWith(caught: caught.length, entries: entries.length);
  }

  /// [catalog] is remembered, because a new one can change what counts.
  static String _encode(ListInfo list) =>
      jsonEncode({...list.toJson(), 'catalog': Catalog.current.version});

  @override
  Future<List<ListInfo>> lists() async {
    await _prepare();
    final found = <ListInfo>[];
    for (final text in (await _data.all(_infos)).values) {
      final Map<String, dynamic> json = jsonDecode(text);
      var list = ListInfo.fromJson(json);
      if (list.kind == ListKind.tracker &&
          json['catalog'] != Catalog.current.version) {
        list = await _data.run([_info(list.id), _items(list.id)],
            (values, writes) {
          final current = values[_info(list.id)];
          if (current == null) return list;
          final counted = _count(ListInfo.fromJson(jsonDecode(current)),
              _entries(values[_items(list.id)]));
          writes[_info(list.id)] = _encode(counted);
          return counted;
        });
      }
      found.add(list);
    }
    return found.sorted((a, b) => a.createdAt!.compareTo(b.createdAt!));
  }

  /// Changes one list. [body] gets it with its Pokémon.
  Future<ListInfo> _edit(
      String id, ListInfo Function(ListInfo, List<Entry>, Map<String, String?>) body) {
    return _data.run([_info(id), _items(id)], (values, writes) {
      final text = values[_info(id)];
      if (text == null) throw Exception('This list was deleted.');
      final list = body(ListInfo.fromJson(jsonDecode(text)),
          _entries(values[_items(id)]), writes);
      writes[_info(id)] = _encode(list);
      return list;
    });
  }

  @override
  Future<OpenedList> open(String id, {int? revision}) async {
    await _prepare();
    return _data.run([_info(id), _items(id)], (values, _) {
      final text = values[_info(id)];
      if (text == null) throw Exception('This list was deleted.');
      return (
        info: ListInfo.fromJson(jsonDecode(text)),
        entries: _entries(values[_items(id)])
      );
    });
  }

  @override
  Future<ListInfo> create(ListInfo list) async {
    await _prepare();
    _data.keep().ignore();
    return _data.run([_info(list.id)], (values, writes) {
      final text = values[_info(list.id)];
      if (text != null) return ListInfo.fromJson(jsonDecode(text));
      final created = list.copyWith(
          createdAt: DateTime.now(),
          seenCatalogVersion: Catalog.current.version);
      writes[_info(list.id)] = _encode(created);
      return created;
    });
  }

  @override
  Future<ListInfo> change(String id, int revision,
          {List<Entry> upsert = const [], List<String> remove = const []}) =>
      _edit(id, (list, entries, writes) {
        if (list.revision != revision) throw ListChangedException();
        final changed = applyChange(entries, upsert, remove);
        writes[_items(id)] = jsonEncode(changed);
        return _count(list, changed).copyWith(revision: revision + 1);
      });

  @override
  Future<ListInfo> update(String id,
          {bool completed = false, int? seenCatalogVersion}) =>
      _edit(
          id,
          (list, _, __) => list.copyWith(
              completedAt:
                  completed ? list.completedAt ?? DateTime.now() : null,
              seenCatalogVersion: seenCatalogVersion));

  @override
  Future<void> delete(String id) => _data.run([], (_, writes) {
        writes[_info(id)] = null;
        writes[_items(id)] = null;
      });

  @override
  Future<Preferences> preferences() => _data.run([_preferences], (values, _) {
        final text = values[_preferences];
        return Preferences.fromJson(text == null ? const {} : jsonDecode(text));
      });

  @override
  Future<void> savePreferences(Preferences preferences) =>
      _data.run([], (_, writes) {
        writes[_preferences] = jsonEncode(preferences.toJson());
      });

  /// Every list that holds something worth moving to an account. Trackers
  /// count even when they are still empty.
  Future<List<OpenedList>> export() async {
    final all = <OpenedList>[];
    for (final list in await lists()) {
      final opened = await open(list.id);
      if (!list.kind.isPersonal || opened.entries.isNotEmpty) all.add(opened);
    }
    return all;
  }
}
