import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/utils/trackers_manager.dart';

import 'test_scenarios.dart';
import 'test_utils.dart';

/// After an intended data change, rewrite the expected files with
/// `UPDATE_TRACKERS=1 flutter test test/tracker_test.dart` and review the diff.
final _update = Platform.environment.containsKey('UPDATE_TRACKERS');

void main() {
  setUpAll(useTestCatalog);

  for (final (file, game, dex, type) in trackers) {
    test('Create tracker: $file', () async {
      final tracker = await createTracker(file, game, dex, type, save: false);
      final expected = File('test/tracker_data/$file.txt');
      final actual = describe(tracker.pokemons);
      if (_update) expected.writeAsStringSync(actual);
      expect(actual, expected.readAsStringSync());
    });
  }

  test('every Pokémon in every tracker has its own place in the dex', () {
    var checked = 0;
    for (final game in Catalog.current.games) {
      for (final dex in game.dexes) {
        for (final type in dex.trackerTypes) {
          final slots = buildTracker('', game.name, dex.name, type)
              .pokemons
              .asFlatList();
          final reason = '${game.name} ${dex.name} $type';
          expect(slots.map((item) => item.slot).toSet().length, slots.length,
              reason: reason);
          for (final item in slots) {
            expect(Catalog.current.isInDex(item.slug, game.slug, dex.slug),
                isTrue,
                reason: '$reason ${item.slug}');
            expect(item.isTouched, isFalse);
          }
          checked++;
        }
      }
    }
    expect(checked, 352);
  });

  test('every offered tracker has Pokémon with pictures', () async {
    for (final game in Dex.availableGames()) {
      final dexes = Dex.availableDex(game);
      expect(dexes, isNotEmpty, reason: game);
      for (final dex in dexes) {
        final types = Dex.availableTrackerType(game, dex);
        expect(types, isNotEmpty, reason: '$game $dex');
        for (final type in types) {
          final tracker = await createTracker('', game, dex, type, save: false);
          // Everything announced for Winds and Waves is still shiny locked.
          if (!type.contains('Shiny')) {
            expect(tracker.pokemons, isNotEmpty, reason: '$game $dex $type');
          }
          for (final Item item in tracker.pokemons.asFlatList()) {
            expect(item.dexForm, isNotNull, reason: item.name);
            expect(item.imageUrl, startsWith(imagesUrl));
          }
        }
      }
    }
  });

  test('both Urshifu are in the Pokémon GO living dex', () async {
    final tracker = await createTracker(
        '', 'Pokemon Go', 'Regional', 'Living Dex',
        save: false);
    final urshifu =
        tracker.pokemons.singleWhere((item) => item.name == 'Urshifu');
    expect(urshifu.forms.map((form) => form.dexForm?.ref),
        ['urshifu-single-strike-style', 'urshifu-rapid-strike-style']);
  });

  test('Pokémon GO has a dex with only its Megas', () async {
    final tracker = await createTracker('', 'Pokemon Go', 'Megas', 'Basic',
        save: false);
    final names = tracker.pokemons.map((item) => item.name);
    expect(names, hasLength(64));
    expect(names, everyElement(anyOf(startsWith('Mega '), startsWith('Primal '))));
    expect(names, containsAll(['Mega Clefable', 'Mega Mewtwo X', 'Mega Mewtwo Y']));
  });

  test('a Megas tracker has every Mega in its dex', () async {
    for (final (game, count) in [
      ('Pokemon X', 28),
      ('Pokemon Y', 28),
      ('Pokemon Omega Ruby', 50),
      ('Pokemon Alpha Sapphire', 50),
      ('Pokemon Sun', 50),
      ('Pokemon Moon', 50),
      ('Pokemon Ultra Sun', 50),
      ('Pokemon Ultra Moon', 50),
      ("Let's Go Pikachu", 15),
      ("Let's Go Eevee", 15),
      ('Pokemon Legends: Z-A', 96),
      ('Pokemon Go', 64),
    ]) {
      final tracker =
          await createTracker('', game, 'Megas', 'Basic', save: false);
      final slugs = tracker.pokemons.map((item) => item.slug).toSet();
      expect(slugs, hasLength(count), reason: game);
      expect(tracker.pokemons, hasLength(count), reason: game);
    }
  });

  test('a dex shows its own regional form first', () async {
    for (final (game, dex, species, main, others) in [
      ('Pokemon Sword', 'Isle of Armor', '0079', 'Galarian Slowpoke', ['Slowpoke']),
      ('Pokemon Sword', 'Regional', '0077', 'Galarian Ponyta', ['Ponyta']),
      ('Pokemon Shield', 'Regional', '0077', 'Galarian Ponyta', ['Ponyta']),
      ('Pokemon Shield', 'Regional', '0083', "Galarian Farfetch'd", ["Farfetch'd"]),
      ('Pokemon Legends: Arceus', 'Regional', '0215', 'Hisuian Sneasel', ['Sneasel']),
    ]) {
      final reason = '$game $dex $main';
      final basic = await createTracker('', game, dex, 'Basic', save: false);
      final item =
          basic.pokemons.singleWhere((item) => item.natDexNumber == species);
      expect(item.name, main, reason: reason);
      expect(item.forms, isEmpty, reason: reason);

      final living =
          await createTracker('', game, dex, 'Living Dex', save: false);
      final group =
          living.pokemons.singleWhere((item) => item.natDexNumber == species);
      expect(group.name, main, reason: reason);
      expect(group.forms.map((form) => form.name).toSet(), {main, ...others},
          reason: reason);
      expect(group.forms.first.name, main, reason: reason);
    }
  });

  test('Pokemon Go can be chosen for a tracker', () async {
    expect(Dex.availableGames(), contains('Pokemon Go'));
    expect(Dex.availableDex('Pokemon Go'), ['Regional', 'Megas']);
    for (final type in Dex.availableTrackerType('Pokemon Go', 'Regional')) {
      final tracker =
          await createTracker('', 'Pokemon Go', 'Regional', type, save: false);
      expect(tracker.pokemons.length, greaterThan(500), reason: type);
    }
  });

  test('Dusk Form Lycanroc is an event form in Ultra Sun and Ultra Moon',
      () async {
    for (final game in ['Pokemon Ultra Sun', 'Pokemon Ultra Moon']) {
      final living =
          await createTracker('', game, 'Regional', 'Living Dex', save: false);
      final group =
          living.pokemons.singleWhere((item) => item.natDexNumber == '0745');
      final dusk =
          group.forms.singleWhere((form) => form.formName == 'Dusk Form');
      expect(group.forms.length, 3, reason: game);
      expect(dusk.game.notes, 'Event', reason: game);
    }
  });

  test('a living dex shows male and female separately', () async {
    final tracker = await createTracker(
        '', 'Pokemon Scarlet', 'Regional', 'Shiny Living Dex',
        save: false);
    final pyroar =
        tracker.pokemons.firstWhere((item) => item.name == 'Pyroar');
    final [male, female] = pyroar.forms;
    expect([male.displayName, female.displayName], ['Pyroar ♂', 'Pyroar ♀']);
    expect(male.imageUrl, isNot(female.imageUrl));
  });
}
