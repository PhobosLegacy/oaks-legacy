import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/data/list_file.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/list_info.dart';
import 'package:uuid/uuid.dart';

const _custom = 'Custom';

/// What the list of trackers shows for each one.
class TrackerSummary {
  TrackerSummary(this.info, {required this.total, required this.added});

  final ListInfo info;
  final int total;

  /// How many Pokémon joined its dex since it was last opened.
  final int added;

  String get id => info.id;
  String get name => info.name;
  bool get isCustom => info.kind == ListKind.customTracker;
  String get game => isCustom
      ? _custom
      : Catalog.current.gameBySlug(info.game)?.name ?? info.game!;
  String get dex => isCustom
      ? _custom
      : Catalog.current.dexBySlug(info.game, info.dex)?.name ?? info.dex!;
  String get type =>
      isCustom ? _custom : Catalog.trackerTypes[info.trackerType]!;
  DateTime? get completedAt => info.completedAt;
  int get missing => total > info.caught ? total - info.caught : 0;

  double get percentage =>
      total == 0 ? 0 : (info.caught / total * 100).clamp(0, 100).toDouble();
}

/// An open tracker. Its Pokémon come from the catalog, filled in with what
/// was logged, so a dex that grows shows up by itself.
class Tracker {
  Tracker.create(this.name, this.game, this.dex, this.type, this.pokemons,
      {String? id})
      : id = id ?? const Uuid().v4();

  Tracker.custom()
      : this.create('Custom Tracker', _custom, _custom, _custom, []);

  final String id;
  String name;
  final String game;
  final String dex;
  final String type;
  List<Item> pokemons;

  /// Its saved state. Null until the first save.
  ListFile? file;

  /// How many Pokémon joined its dex since it was last opened.
  int added = 0;

  bool get isCustom => game == _custom;

  /// Every single Pokémon to catch, without the entries that only group them.
  List<Item> get _slots => pokemons.asFlatList();

  int total() => _slots.length;

  int capturedTotal() => _slots.where((item) => item.captured).length;

  int missingTotal() => total() - capturedTotal();

  bool get isComplete => total() > 0 && missingTotal() == 0;

  String percentage() {
    final all = total();
    return (all == 0 ? 0.0 : capturedTotal() / all * 100).toStringAsFixed(2);
  }

  applyAllFilters(
      List<FilterType> filters, String? words, List<String>? types) {
    List<Item> temp = [];
    temp.addAll(pokemons.toList());

    for (var filter in filters) {
      switch (filter) {
        case FilterType.byValue:
          temp = temp.findByName(words!);
          break;
        case FilterType.byType:
          if (types != null && types.isNotEmpty) {
            temp = temp.findByType(types);
          }
          break;
        case FilterType.captured:
          temp = temp
              .where((element) =>
                  isPokemonCaptured(element) == CaptureType.full ||
                  isPokemonCaptured(element) == CaptureType.partial)
              .toList();
          break;
        case FilterType.notCaptured:
          temp = temp
              .where((element) =>
                  isPokemonCaptured(element) == CaptureType.empty ||
                  isPokemonCaptured(element) == CaptureType.partial)
              .toList();
          break;
        case FilterType.exclusiveOnly:
          temp = temp.where((element) => element.game.notes != "").toList();
          break;

        // case FilterType.byType:
        //   if (types != null && types.isNotEmpty) {
        //     temp = temp
        //         .where((element) =>
        //             containsType(types, element.type1) ||
        //             containsType(types, element.type2))
        //         .toList();
        //   }
        //   break;
        case FilterType.numAsc:
          temp.sort((a, b) => a.number.compareTo(b.number));
          break;
        case FilterType.numDesc:
          temp.sort((a, b) => b.number.compareTo(a.number));
          break;
        case FilterType.nameAsc:
          temp.sort((a, b) => a.name.compareTo(b.name));
          break;
        case FilterType.nameDesc:
          temp.sort((a, b) => b.name.compareTo(a.name));
          break;
        case FilterType.flatList:
          temp = temp.asFlatList();
          break;
        default:
          return pokemons;
      }
    }

    return temp;
  }

  // containsType(List<String>? values, PokemonType? type) {
  //   if (type == null) return false;
  //   return values!.contains(type.name);
  // }

  List<String> trackerInfo() => [game, dex, type];

  static CaptureType isPokemonCaptured(Item pokemon) =>
      Item.isCaptured(pokemon);

  static bool keepTabOpen(Item pokemon) {
    switch (isPokemonCaptured(pokemon)) {
      case CaptureType.full:
      case CaptureType.partial:
        return true;
      case CaptureType.empty:
        return false;
    }
  }
}
