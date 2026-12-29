import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/pokemon.dart';

const imagesUrl = 'https://images.test/';

/// Published catalog 6, as the app downloads it.
Map<String, dynamic> catalogJson() => jsonDecode(utf8.decode(
    gzip.decode(File('test/data/catalog.json.gz').readAsBytesSync())));

void useTestCatalog() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Catalog.current = Catalog.fromJson(catalogJson(), imagesUrl: imagesUrl);
  kPokedex = Catalog.current.pokedex;
}

Pokemon species(String number) =>
    kPokedex.firstWhere((pokemon) => pokemon.number == number);

/// A tracker as text, one line per entry with its forms indented, in the
/// format of test/tracker_data.
String describe(List<Item> items, [int depth = 0]) => items.map((item) {
      final parts = [
        '#${item.number}',
        item.natDexNumber,
        item.name,
        if (item.formName.isNotEmpty) 'form=${item.formName}',
        if (item.displayName != item.name) 'shows=${item.displayName}',
        [item.type1.name, if (item.type2 != null) item.type2!.name].join('/'),
        if (item.gender != PokemonGender.undefinied) item.gender.name,
        if (item.game.notes.isNotEmpty) item.game.notes,
        if (item.game.shinyLocked == 'LOCKED') 'shiny locked',
        if (item.isShiny) 'shiny',
      ];
      return '${'  ' * depth}${parts.join(' | ')}\n'
          '${describe(item.forms, depth + 1)}';
    }).join();
