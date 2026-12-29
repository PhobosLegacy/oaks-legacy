import 'dart:math' as math;

import 'package:oaks_legacy/data/data_store.dart';
import 'package:oaks_legacy/models/list_info.dart';

/// One open tracker or list. It remembers what was saved last, so only what
/// changed is sent, and changes made on another device are kept.
class ListFile {
  ListFile(this._store, this.info, List<Entry> entries)
      : _saved = {for (final entry in entries) entry['id']: entry};

  final DataStore _store;
  ListInfo info;
  Map<String, Entry> _saved;
  Future<void> _last = Future.value();

  /// IDs of ours that the stored list already had under another ID.
  final Map<String, String> _renamed = {};

  /// The store takes at most this many in one change.
  static const _batch = 5000;

  /// What was saved last.
  List<Entry> get entries => _saved.values.toList();

  /// Leaves Pokémon that can't be shown (no longer in the dex, or unknown to
  /// this version of the catalog) alone from now on, instead of deleting them.
  void hide(Iterable<String> ids) => ids.toList().forEach(_saved.remove);

  /// Makes [entries] the content of the list. Saves run one after another.
  Future<void> save(List<Entry> entries) {
    final save = _last.then((_) => _save(entries));
    _last = save.catchError((_) {});
    return save;
  }

  Future<void> _save(List<Entry> entries) async {
    for (var attempt = 1;; attempt++) {
      final wanted = <String, Entry>{};
      for (final entry in entries) {
        final id = _renamed[entry['id']] ?? entry['id'];
        wanted[id] = {...entry, 'id': id};
      }
      final upsert = [
        for (final MapEntry(:key, :value) in wanted.entries)
          if (!sameEntry(_saved[key], value)) value
      ];
      final remove = [
        for (final id in _saved.keys)
          if (!wanted.containsKey(id)) id
      ];
      if (upsert.isEmpty && remove.isEmpty) return;
      try {
        await _send(upsert, remove);
        _saved = wanted;
        return;
      } on ListChangedException {
        if (attempt == 4) rethrow;
        await _catchUp(upsert);
      }
    }
  }

  Future<void> _send(List<Entry> upsert, List<String> remove) async {
    List<T> part<T>(List<T> all, int from) =>
        all.sublist(math.min(from, all.length), math.min(from + _batch, all.length));
    for (var from = 0;
        from < math.max(upsert.length, remove.length);
        from += _batch) {
      info = await _store.change(info.id, info.revision,
          upsert: part(upsert, from), remove: part(remove, from));
    }
  }

  /// Another device changed the list: take its latest state, so our change
  /// goes on top of it. A Pokémon caught on both keeps one entry.
  Future<void> _catchUp(List<Entry> upsert) async {
    final latest = await _store.open(info.id);
    info = latest.info;
    if (info.kind != ListKind.tracker) return;
    String slot(Entry entry) => '${entry['form']}|${entry['gender_slot']}';
    final stored = {
      for (final entry in latest.entries) slot(entry): entry['id'] as String
    };
    for (final entry in upsert) {
      final String id = entry['id'];
      final other = stored[slot(entry)];
      if (other == null || other == id) continue;
      _renamed.updateAll((_, to) => to == id ? other : to);
      _renamed[id] = other;
    }
  }

  Future<void> update({bool completed = false, int? seenCatalogVersion}) async {
    final updated = await _store.update(info.id,
        completed: completed, seenCatalogVersion: seenCatalogVersion);
    // A save may have finished meanwhile; its revision is the newer one.
    info = info.copyWith(
        completedAt: updated.completedAt,
        seenCatalogVersion: updated.seenCatalogVersion);
  }
}
