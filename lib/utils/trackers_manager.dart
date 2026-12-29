import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/data/list_file.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/list_info.dart';
import 'package:oaks_legacy/models/pokemon.dart';
import 'package:oaks_legacy/models/tracker.dart';
import 'package:oaks_legacy/utils/items_manager.dart';

/// For each kind of tracker, the catalog version that added each Pokémon.
/// Kept per catalog, since building one takes a moment.
final Expando<Map<String, List<int>>> _sinceCache = Expando();

List<int> _since(ListInfo info) =>
    (_sinceCache[Catalog.current] ??=
            {})['${info.game}|${info.dex}|${info.trackerType}'] ??=
        _blank(info)
            .pokemons
            .asFlatList()
            .map((item) => item.game.since)
            .toList();

/// The tracker as it is before anything is caught.
Tracker _blank(ListInfo info) {
  final summary = TrackerSummary(info, total: 0, added: 0);
  return buildTracker(info.name, summary.game, summary.dex, summary.type,
      id: info.id);
}

TrackerSummary _summary(ListInfo info) {
  if (info.kind == ListKind.customTracker) {
    return TrackerSummary(info, total: info.entries, added: 0);
  }
  final since = _since(info);
  final seen = info.seenCatalogVersion;
  return TrackerSummary(info,
      total: since.length,
      added: seen == null ? 0 : since.where((version) => version > seen).length);
}

Future<List<TrackerSummary>> getAllTrackers() async => [
      for (final info in await DataManager.store.lists())
        if (!info.kind.isPersonal) _summary(info)
    ];

Future<Tracker> getTracker(String id) async {
  final (:info, :entries) = await DataManager.store.open(id);
  final file = ListFile(DataManager.store, info, entries);
  final summary = _summary(info);
  final tracker = Tracker.create(
      info.name, summary.game, summary.dex, summary.type, [],
      id: id)
    ..file = file
    ..added = summary.added;
  restoreTracker(tracker, hideUnknown: true);
  // Neither changes what is on screen, so a failure can wait for next time.
  if (info.kind == ListKind.tracker &&
      (info.seenCatalogVersion ?? 0) < Catalog.current.version) {
    file.update(seenCatalogVersion: Catalog.current.version).ignore();
  }
  _noteCompletion(tracker).ignore();
  return tracker;
}

/// Puts [tracker] back to what was saved last.
void restoreTracker(Tracker tracker, {bool hideUnknown = false}) {
  final file = tracker.file;
  final entries = file?.entries ?? const <Entry>[];
  final hidden = <String>{};
  if (tracker.isCustom) {
    final items = <Item>[];
    for (final entry in entries) {
      final item = itemFromEntry(entry, custom: true);
      item == null ? hidden.add(entry['id']) : items.add(item);
    }
    tracker.pokemons = items;
  } else {
    tracker.pokemons = buildTracker(
            tracker.name, tracker.game, tracker.dex, tracker.type)
        .pokemons;
    hidden.addAll(_fill(tracker, entries));
  }
  if (hideUnknown) file?.hide(hidden);
}

/// Fills in the logged Pokémon and returns the IDs that have no place in this
/// tracker.
Iterable<String> _fill(Tracker tracker, List<Entry> entries) {
  final slots = {
    for (final item in tracker.pokemons.asFlatList()) item.slot: item
  };
  final hidden = <String>[];
  for (final entry in entries) {
    final item = slots['${entry['form']}|${entry['gender_slot'] ?? 'any'}'];
    item == null ? hidden.add(entry['id']) : item.apply(entry);
  }
  return hidden;
}

/// A custom tracker keeps every chosen Pokémon and their order. An official
/// one keeps only what was logged; the rest comes from the catalog.
List<Entry> _entries(Tracker tracker) => tracker.isCustom
    ? [
        for (final (index, item) in tracker.pokemons.indexed)
          item.toEntry(position: index)
      ]
    : [
        for (final item in tracker.pokemons.asFlatList())
          if (item.isTouched) item.toEntry()
      ];

Future<void> saveTracker(Tracker tracker) async {
  // Read now: more edits can follow while this is being saved.
  final entries = _entries(tracker);
  final file = tracker.file ??= ListFile(
      DataManager.store,
      await DataManager.store.create(ListInfo(
        id: tracker.id,
        kind: tracker.isCustom ? ListKind.customTracker : ListKind.tracker,
        name: tracker.name,
        game: Catalog.current.game(tracker.game)?.slug,
        dex: Catalog.current.dex(tracker.game, tracker.dex)?.slug,
        trackerType: Catalog.trackerTypes.entries
            .firstWhereOrNull((type) => type.value == tracker.type)
            ?.key,
      )),
      const []);
  await file.save(entries);
  _noteCompletion(tracker).ignore();
}

/// Remembers the first time a tracker is complete.
Future<void> _noteCompletion(Tracker tracker) async {
  final file = tracker.file!;
  if (file.info.completedAt == null && tracker.isComplete) {
    await file.update(completed: true);
  }
}

Future<void> deleteTracker(String id) => DataManager.store.delete(id);

// ------------------------------------------------------------ backup files

const _backupFormat = 'oaks-legacy-tracker';

String exportTracker(Tracker tracker) => jsonEncode({
      'format': _backupFormat,
      'version': 1,
      'name': tracker.name,
      'game': Catalog.current.game(tracker.game)?.slug,
      'dex': Catalog.current.dex(tracker.game, tracker.dex)?.slug,
      'tracker_type': Catalog.trackerTypes.entries
          .firstWhereOrNull((type) => type.value == tracker.type)
          ?.key,
      'items': [
        for (final entry in _entries(tracker))
          {...entry}..remove('source_list_id')
      ],
    });

/// Saves the tracker in a backup file as a new one.
Future<Tracker> importTracker(String text) async {
  final Tracker tracker;
  try {
    final Map<String, dynamic> json = jsonDecode(text);
    if (json['pokemons'] != null) {
      throw const FormatException(
          "This backup is from an older version of Oak's Legacy and can't be "
          'imported.');
    }
    if (json['format'] != _backupFormat || json['version'] != 1) {
      throw const FormatException("This isn't an Oak's Legacy backup file.");
    }
    final info = ListInfo(
      id: '',
      kind: json['game'] == null ? ListKind.customTracker : ListKind.tracker,
      name: '${json['name']}'.trim().isEmpty ? 'Tracker' : json['name'],
      game: json['game'],
      dex: json['dex'],
      trackerType: json['tracker_type'],
    );
    final entries = [
      for (final Map<String, dynamic> entry in json['items'])
        compactEntry({...entry, 'source_list_id': null})
    ];
    if (info.kind == ListKind.customTracker) {
      tracker = Tracker.custom()..name = info.name;
      tracker.pokemons = [
        for (final entry in entries)
          if (itemFromEntry(entry, custom: true) case final item?) item
      ];
    } else {
      final dex = Catalog.current.dexBySlug(info.game, info.dex);
      if (dex == null ||
          !dex.trackerTypes.contains(Catalog.trackerTypes[info.trackerType])) {
        throw const FormatException("This backup is for a dex the app doesn't have.");
      }
      final summary = TrackerSummary(info, total: 0, added: 0);
      tracker = buildTracker(info.name, summary.game, summary.dex, summary.type);
      _fill(tracker, entries);
    }
  } on FormatException catch (error) {
    // The JSON decoder's own message means nothing to most people.
    throw Exception(error.source == null
        ? error.message
        : "This isn't an Oak's Legacy backup file.");
  } catch (_) {
    throw Exception("This backup file is damaged and can't be read.");
  }
  // The file may be imported twice, or next to the original.
  for (final item in tracker.pokemons.asFlatList()) {
    item.id = Item.newId();
  }
  await saveTracker(tracker);
  return tracker;
}

// --------------------------------------------------------- from the catalog

Future<Tracker> createTracker(
    String trackerName, String gameName, String dexName, String trackerType,
    {bool save = true}) async {
  final tracker = buildTracker(trackerName, gameName, dexName, trackerType);
  if (save) await saveTracker(tracker);
  return tracker;
}

Tracker buildTracker(
    String trackerName, String gameName, String dexName, String trackerType,
    {String? id}) {
  bool isShinyTracker = trackerType.contains("Shiny");
  bool isLivingDexTracker = trackerType.contains("Living");

  Tracker tracker =
      Tracker.create(trackerName, gameName, dexName, trackerType, [], id: id);

  for (var pokemon in kPokedex) {
    Item? item = checkPokemon(pokemon,
        gameName: gameName,
        dexName: dexName,
        isShinyTracker: isShinyTracker);
    if (item != null) {
      item = _withMainForm(item);
      if (isLivingDexTracker) {
        if (item.hasGenderDiff()) {
          Item female = Item.copy(item);
          female.gender = PokemonGender.female;
          female.genderSlot = SpriteGender.female;
          female.label = "${female.name} ♀";

          Item male = Item.copy(item);
          male.gender = PokemonGender.male;
          male.genderSlot = SpriteGender.male;
          male.label = "${male.name} ♂";

          item.forms.insert(0, male);
          item.forms.insert(1, female);
        }
      }
      //(dexPokemon.formName == "") ? dexPokemon.name : dexPokemon.formName,
      item.label = item.name;
      tracker.pokemons.add(item);
    }
  }

  tracker = applyTrackerChanges(tracker, isLivingDexTracker);
  // Keeps catalog order between entries that share a number.
  final useNatDex = tracker.pokemons.any((element) => element.number == "");
  String number(Item item) => useNatDex ? item.natDexNumber : item.number;
  mergeSort(tracker.pokemons,
      compare: (a, b) => number(a).compareTo(number(b)));

  for (final item in tracker.pokemons.asFlatList()) {
    item.markUntouched();
  }

  return tracker;
}

//Some tracker requires specific changes or additions to the Pokemon
Tracker applyTrackerChanges(Tracker tracker, bool isLivingDexTracker) {
  final layout = Catalog.current.dex(tracker.game, tracker.dex)?.layout;
  if (layout == TrackerLayout.flatWithParent) {
    List<Item> flatList = [];
    for (var pokemon in tracker.pokemons) {
      flatList.addAll(flatIt(pokemon, includeParent: true));
    }
    for (var element in flatList) {
      element.label = element.name.replaceAll("Gigantamax", "G. ");
    }
    tracker.pokemons = flatList;
  }

  if (layout == TrackerLayout.flat) {
    List<Item> flatList = [];
    for (var pokemon in tracker.pokemons) {
      final forms = flatIt(pokemon);
      // The first listed form stands in for a species that isn't in the dex
      // itself, such as Mega Charizard X, so it needs its own place too.
      if (forms.every((form) => form.slug != pokemon.slug)) {
        flatList.add(pokemon);
      }
      flatList.addAll(forms);
    }
    tracker.pokemons = flatList;
  }

  if (!isLivingDexTracker) {
    for (var pokemon in tracker.pokemons) {
      pokemon.forms.clear();
    }
  }

  return tracker;
}

List<Item> flatIt(Item pokemon, {bool includeParent = false}) {
  List<Item> flat = [];
  if (pokemon.forms.isEmpty) return [pokemon];
  for (var form in pokemon.forms) {
    if (form.forms.isEmpty) {
      if (includeParent) flat.add(pokemon);
      flat.add(form);
    } else {
      flat.addAll(flatIt(form));
    }
  }
  return flat;
}

Item? checkPokemon(Pokemon pokemon,
    {required String gameName,
    required String dexName,
    required bool isShinyTracker}) {
  Item? item;

  if (pokemon.forms.isEmpty && pokemon.hasGameAndDex(gameName, dexName)) {
    Game game = pokemon.getGameDex(gameName, dexName);
    if ((isShinyTracker && game.shinyLocked == "UNLOCKED") || !isShinyTracker) {
      item = createNewItem(pokemon, game, isShinyTracker);
    }
  } else if (pokemon.forms.isNotEmpty) {
    List<Item> forms = [];
    for (var form in pokemon.forms) {
      Item? itemFromForm = checkPokemon(form,
          gameName: gameName,
          dexName: dexName,
          isShinyTracker: isShinyTracker);

      if (itemFromForm != null) {
        forms.add(itemFromForm);
      }
    }
    if (pokemon.hasGameAndDex(gameName, dexName)) {
      Game game = pokemon.getGameDex(gameName, dexName);
      if ((isShinyTracker && game.shinyLocked == "UNLOCKED") ||
          !isShinyTracker) {
        item = createNewItem(pokemon, game, isShinyTracker);
        item.forms.addAll(forms);

        if (item.hasGenderDiff() || item.forms.length == 1) {
          item.forms.removeAt(0);
        }
      }
    } else if (forms.isNotEmpty) {
      item = forms[0];
      forms.removeAt(0);
      item.forms.addAll(forms);
    }
  }

  //To avoid a exclusive pokemon with form to be the main parent
  if (item != null && item.forms.isNotEmpty) {
    //if notes is not empty means it is an exclusive form
    if (item.game.notes != "" &&
        item.forms.any((element) => element.game.notes == "")) {
      List<Item> flattened = flat(item);
      flattened = removeDuplicates(flattened);

      Item parent =
          item.forms.firstWhere((element) => element.game.notes.isEmpty);
      parent.forms.clear();
      flattened.removeWhere((element) => element.ref == parent.ref);
      parent.forms.insert(0, Item.copy(parent));
      parent.forms.addAll(flattened);

      return parent;
    }
  }

  return item;
}

/// Moves the dex's main form to the front, such as Galarian Slowpoke in Sword.
Item _withMainForm(Item item) {
  if (item.game.isMain) return item;
  final all = <String, Item>{};
  void collect(Item item) {
    all.putIfAbsent(item.slug, () => Item.copy(item)..forms.clear());
    item.forms.forEach(collect);
  }

  collect(item);
  final main = all.values.firstWhereOrNull((form) => form.game.isMain);
  if (main == null) return item;
  return Item.copy(main)
    ..forms.addAll([
      // With separate male and female entries, those take its place.
      if (!main.hasGenderDiff()) main,
      ...all.values.where((form) => form != main),
    ]);
}

List<Item> flat(Item item) {
  List<Item> flat = [];
  if (item.forms.isEmpty) return [item];
  for (var form in item.forms) {
    flat.add(Item.copy(item));
    if (form.forms.isEmpty) {
      flat.add(form);
    } else {
      flat.addAll(flatIt(form));
    }
  }
  return flat;
}

List<Item> removeDuplicates(List<Item> items) {
  Set<String> seenRefs = {};
  List<Item> uniqueItems = [];

  for (Item item in items) {
    if (seenRefs.add(item.ref)) uniqueItems.add(item);
  }

  return uniqueItems;
}

Item createNewItem(Pokemon pokemon, Game game, bool isShinyTracker) {
  Item item = Item.fromDex(pokemon, game, useGameDexNumber: true);
  item.forms.clear();
  item.label = (item.formName == "") ? item.name : item.formName;
  if (isShinyTracker) {
    item.attributes.add(PokemonAttributes.isShiny);
  }
  return item;
}
