import 'package:collection/collection.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/data/list_file.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/list_info.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

/// A saved Pokémon ready for the screens. Null when this version of the
/// catalog doesn't have it.
Item? itemFromEntry(Entry entry, {bool custom = false}) {
  final pokemon = Catalog.current.form(entry['form']);
  if (pokemon == null) return null;
  DexData.ensure(kPokedex);
  final item = Item.fromDex(pokemon.withForms(const []), Game.none())
    ..label = DexData.formFor(pokemon)?.label ?? pokemon.name
    ..apply(entry);
  if (custom) item.number = entry['custom_number'] ?? '';
  return item;
}

/// An open personal list: Collection, Looking For or For Trade.
class ItemList {
  ItemList._(this._file) {
    final hidden = <String>[];
    for (final entry in _file.entries) {
      final item = itemFromEntry(entry);
      item == null ? hidden.add(entry['id']) : items.add(item);
    }
    _file.hide(hidden);
  }

  final ListFile _file;
  final List<Item> items = [];

  static Future<ListInfo> _find(ListKind kind) async =>
      (await DataManager.store.lists()).firstWhere((list) => list.kind == kind);

  static Future<ItemList> open(ListKind kind) async {
    final (:info, :entries) =
        await DataManager.store.open((await _find(kind)).id);
    return ItemList._(ListFile(DataManager.store, info, entries));
  }

  Future<void> save() =>
      _file.save([for (final item in items) item.toEntry()]);

  /// Adds one Pokémon without reading the rest of the list.
  static Future<void> add(ListKind kind, Item item) async =>
      ListFile(DataManager.store, await _find(kind), const [])
          .save([item.toEntry()]);
}

/// Copies caught Pokémon from a tracker into the collection. Sending the same
/// ones again updates the copies instead of adding more. Returns how many.
Future<int> sendToCollection(String trackerId, List<Item> shown) async {
  final caught = shown.asFlatList().where((item) => item.captured).toList();
  final collection = await ItemList.open(ListKind.collection);
  // A custom tracker can hold the same form more than once.
  final sent = groupBy(
      collection.items.where((item) => item.sourceList == trackerId),
      (Item item) => item.slot);
  for (final item in caught) {
    final copy = Item.copy(item)..sourceList = trackerId;
    final earlier = sent[item.slot];
    if (earlier != null && earlier.isNotEmpty) {
      final old = earlier.removeAt(0);
      copy.id = old.id;
      collection.items[collection.items.indexOf(old)] = copy;
    } else {
      collection.items.add(copy);
    }
  }
  await collection.save();
  return caught.length;
}

/// How many of one form are in each personal list.
Future<Map<ListKind, int>> countInLists(String slug) async => {
      for (final list in await DataManager.store.lists())
        if (list.kind.isPersonal)
          list.kind: list.entries == 0
              ? 0
              : (await DataManager.store.open(list.id, revision: list.revision))
                  .entries
                  .where((entry) => entry['form'] == slug)
                  .length
    };
