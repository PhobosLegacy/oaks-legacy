import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/api.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/data/file_manager.dart';
import 'package:oaks_legacy/data/key_value.dart';
import 'package:oaks_legacy/data/session.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/list_info.dart';
import 'package:oaks_legacy/models/tracker.dart';
import 'package:oaks_legacy/utils/items_manager.dart';
import 'package:oaks_legacy/utils/trackers_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_server.dart';
import 'test_utils.dart';

const scarlet = 'Pokemon Scarlet';

void main() {
  late FakeServer server;

  setUp(() async {
    useTestCatalog();
    SharedPreferences.setMockInitialValues({});
    await FileManager.loadPreferences();
    server = FakeServer();
    await DataManager.start(server.api, data: KeyValue());
  });

  Item slot(Tracker tracker, String form) => tracker.pokemons
      .asFlatList()
      .firstWhere((item) => item.slug == form);

  Future<Tracker> paldea([String type = 'Basic']) =>
      createTracker('Mine', scarlet, 'Regional', type);

  /// The same checks for data on the device and in the account.
  for (final account in [false, true]) {
    group(account ? 'in the account' : 'on the device', () {
      setUp(() async {
        if (account) await DataManager.signIn(loginFor('42'));
      });

      test('a tracker keeps only what was logged', () async {
        final tracker = await paldea('Living Dex');
        slot(tracker, 'pikachu')
          ..captured = true
          ..level = '12';
        await saveTracker(tracker);
        final (:info, :entries) = await DataManager.store.open(tracker.id);
        expect(entries.single['form'], 'pikachu');
        expect([info.caught, info.revision], [1, 2]);

        final again = await getTracker(tracker.id);
        expect(slot(again, 'pikachu').level, '12');
        expect(again.total(), tracker.total());
        expect(again.capturedTotal(), 1);
        final summary = (await getAllTrackers()).single;
        expect([summary.name, summary.game, summary.dex, summary.type],
            ['Mine', scarlet, 'Regional', 'Living Dex']);
        expect(summary.percentage, closeTo(100 / tracker.total(), 0.001));
      });

      test('unchecking a Pokémon removes it again', () async {
        final tracker = await paldea();
        final item = slot(tracker, 'pikachu')
          ..captured = true
          ..catchDate = '2026-01-02';
        await saveTracker(tracker);
        item
          ..captured = false
          ..catchDate = '';
        await saveTracker(tracker);
        expect((await DataManager.store.open(tracker.id)).entries, isEmpty);
      });

      test('edits made on another device are kept', () async {
        final here = await paldea();
        final there = await getTracker(here.id);
        slot(there, 'pikachu').captured = true;
        slot(there, 'raichu').captured = true;
        await saveTracker(there);
        // Pikachu on both, with its own ID on each; Eevee only here.
        slot(here, 'pikachu')
          ..captured = true
          ..level = '50';
        slot(here, 'eevee').captured = true;
        await saveTracker(here);
        final entries = (await DataManager.store.open(here.id)).entries;
        expect(entries.map((e) => e['form']).toSet(),
            {'pikachu', 'raichu', 'eevee'});
        expect(entries, hasLength(3));
        // The merged entry can still be edited and removed.
        slot(here, 'pikachu').level = '51';
        await saveTracker(here);
        slot(here, 'pikachu')
          ..captured = false
          ..level = '?';
        await saveTracker(here);
        expect(
            (await DataManager.store.open(here.id))
                .entries
                .map((e) => e['form'])
                .toSet(),
            {'raichu', 'eevee'});
      });

      test('quick edits are saved in order', () async {
        final tracker = await paldea();
        final saves = <Future<void>>[];
        for (final form in ['pikachu', 'raichu', 'eevee']) {
          slot(tracker, form).captured = true;
          saves.add(saveTracker(tracker));
        }
        await Future.wait(saves);
        expect((await DataManager.store.open(tracker.id)).entries,
            hasLength(3));
      });

      test('a custom tracker keeps its order, numbers and repeats', () async {
        final tracker = Tracker.custom()..name = 'Favourites';
        for (final (number, own) in [
          ('0025', '003'),
          ('0001', ''),
          ('0025', '001')
        ]) {
          tracker.pokemons
              .add(Item.fromDex(species(number).withForms(const []), Game.none())
                ..number = own);
        }
        await saveTracker(tracker);
        final again = await getTracker(tracker.id);
        expect(again.pokemons.map((i) => '${i.name} ${i.number}'),
            ['Pikachu 003', 'Bulbasaur ', 'Pikachu 001']);
        expect((await getAllTrackers()).single.total, 3);
      });

      test('completing a tracker is remembered', () async {
        final tracker =
            await createTracker('Marks', scarlet, 'Mightiest Mark', 'Basic');
        final slots = tracker.pokemons.asFlatList();
        for (final item in slots) {
          item.captured = true;
        }
        await saveTracker(tracker);
        await pumpEventQueue();
        expect((await getAllTrackers()).single.completedAt, isNotNull);
        slots.first.captured = false;
        await saveTracker(tracker);
        final summary = (await getAllTrackers()).single;
        expect(summary.completedAt, isNotNull);
        expect(summary.missing, 1);
      });

      test('caught Pokémon go to the collection once', () async {
        final tracker = await paldea();
        final pikachu = slot(tracker, 'pikachu')..captured = true;
        await saveTracker(tracker);
        expect(await sendToCollection(tracker.id, tracker.pokemons), 1);
        pikachu.level = '99';
        expect(await sendToCollection(tracker.id, tracker.pokemons), 1);
        final list = await ItemList.open(ListKind.collection);
        expect(list.items.single.level, '99');
        expect(list.items.single.id, isNot(pikachu.id));
        expect(await countInLists('pikachu'), {
          ListKind.collection: 1,
          ListKind.lookingFor: 0,
          ListKind.forTrade: 0
        });
      });

      test('adding to a list leaves the rest alone', () async {
        for (final number in ['0001', '0004']) {
          await ItemList.add(
              ListKind.lookingFor, Item.fromDex(species(number), Game.none()));
        }
        final list = await ItemList.open(ListKind.lookingFor);
        expect(list.items.map((i) => i.name), ['Bulbasaur', 'Charmander']);
        list.items.removeAt(0);
        await list.save();
        expect((await ItemList.open(ListKind.lookingFor)).items.single.name,
            'Charmander');
      });

      test('preferences', () async {
        kPreferences
          ..revealUncaught = true
          ..trainerNames.add('Ash');
        await DataManager.savePreferences();
        await DataManager.reload();
        expect(kPreferences.revealUncaught, isTrue);
        expect(kPreferences.trainerNames, ['Ash']);
      });

      test('a deleted tracker is gone', () async {
        final tracker = await paldea();
        await deleteTracker(tracker.id);
        expect(await getAllTrackers(), isEmpty);
      });
    });
  }

  group('when the dex changes', () {
    /// The catalog as it was, without [form] in the regional dex.
    void before(String form) {
      final json = catalogJson()..['version'] = 5;
      for (final dex in json['pokedexes']) {
        if (dex['slug'] != 'regional') continue;
        (dex['entries'] as List).removeWhere((e) => e['form'] == form);
      }
      Catalog.current = Catalog.fromJson(json, imagesUrl: imagesUrl);
      kPokedex = Catalog.current.pokedex;
    }

    /// Version 6, with [form] marked as new in it.
    void after(String form) {
      final json = catalogJson();
      for (final dex in json['pokedexes']) {
        if (dex['slug'] != 'regional') continue;
        for (final entry in dex['entries']) {
          if (entry['form'] == form) entry['since'] = 6;
        }
      }
      Catalog.current = Catalog.fromJson(json, imagesUrl: imagesUrl);
      kPokedex = Catalog.current.pokedex;
    }

    test('new Pokémon join existing trackers', () async {
      before('pikachu');
      final tracker = await paldea();
      for (final item in tracker.pokemons.asFlatList()) {
        item.captured = true;
      }
      await saveTracker(tracker);
      await pumpEventQueue();
      final total = tracker.total();

      after('pikachu');
      var summary = (await getAllTrackers()).single;
      expect([summary.total, summary.added, summary.missing],
          [total + 1, 1, 1]);
      expect(summary.percentage, lessThan(100));
      expect(summary.completedAt, isNotNull);

      final again = await getTracker(tracker.id);
      expect(again.added, 1);
      expect([again.total(), again.missingTotal()], [total + 1, 1]);
      await pumpEventQueue();
      summary = (await getAllTrackers()).single;
      expect(summary.added, 0, reason: 'seen after opening it');
    });

    test('a Pokémon that leaves the dex is hidden, not deleted', () async {
      final tracker = await paldea();
      slot(tracker, 'pikachu').captured = true;
      slot(tracker, 'eevee').captured = true;
      await saveTracker(tracker);

      before('pikachu');
      expect((await getAllTrackers()).single.info.caught, 1);
      final without = await getTracker(tracker.id);
      expect(without.capturedTotal(), 1);
      slot(without, 'eevee').level = '5';
      await saveTracker(without);

      useTestCatalog();
      final back = await getTracker(tracker.id);
      expect(back.capturedTotal(), 2);
    });
  });

  group('backup files', () {
    test('come back as a new tracker', () async {
      final tracker = await paldea('Shiny Living Dex');
      slot(tracker, 'pikachu')
        ..captured = true
        ..nickname = 'Sparky';
      await saveTracker(tracker);
      final copy = await importTracker(exportTracker(tracker));
      expect(copy.id, isNot(tracker.id));
      expect(slot(copy, 'pikachu').displayName, 'Sparky');
      expect(slot(copy, 'pikachu').id, isNot(slot(tracker, 'pikachu').id));
      expect(await getAllTrackers(), hasLength(2));
    });

    test('also for custom trackers', () async {
      final tracker = Tracker.custom()
        ..pokemons.add(
            Item.fromDex(species('0001'), Game.none())..number = '7');
      await saveTracker(tracker);
      final copy = await importTracker(exportTracker(tracker));
      expect(copy.pokemons.single.number, '7');
    });

    test('other files are refused with a clear message', () async {
      Future<void> refused(String text, String message) => expectLater(
          importTracker(text),
          throwsA(predicate((e) => '$e'.contains(message))));
      await refused('{"name":"x","pokemons":[]}', 'older version');
      await refused('hello', "isn't an Oak's Legacy backup");
      await refused('{"a":1}', "isn't an Oak's Legacy backup");
      await refused('[]', 'damaged');
      await refused(
          jsonEncode({
            'format': 'oaks-legacy-tracker',
            'version': 1,
            'name': 'x',
            'game': 'scarlet',
            'dex': 'nowhere',
            'tracker_type': 'basic',
            'items': []
          }),
          "dex the app doesn't have");
      expect(await getAllTrackers(), isEmpty);
    });
  });

  group('account', () {
    test('signing in and out switches between account and device', () async {
      await paldea();
      await DataManager.signIn(loginFor('42'));
      expect(isUserLogged, isTrue);
      expect(await getAllTrackers(), isEmpty);
      await createTracker('Online', scarlet, 'Kitakami', 'Basic');
      await DataManager.signOut();
      expect(isUserLogged, isFalse);
      expect((await getAllTrackers()).single.name, 'Mine');
    });

    test('a login is remembered, and dropped once it is refused', () async {
      final data = KeyValue();
      await DataManager.start(server.api, data: data);
      await DataManager.signIn(loginFor('42'));
      await DataManager.start(server.api, data: data);
      expect(DataManager.account, isNotNull);
      server.failWith = 401;
      await DataManager.start(server.api, data: data);
      expect(DataManager.account, isNull);
      expect(isUserLogged, isFalse);
    });

    test('an expired login is ignored', () {
      expect(
          Session.parse(loginFor('42', valid: const Duration(days: -1))),
          isNull);
      expect(Session.parse('nonsense'), isNull);
    });

    test('offline: what was open can be read but not changed', () async {
      await DataManager.signIn(loginFor('42'));
      final tracker = await paldea();
      slot(tracker, 'pikachu').captured = true;
      await saveTracker(tracker);
      await getAllTrackers();
      await getTracker(tracker.id);
      slot(tracker, 'raichu').captured = true;
      await saveTracker(tracker); // The copy has to follow this too.

      server.offline = true;
      final copy = await getTracker(tracker.id);
      expect(copy.capturedTotal(), 2);
      expect(DataManager.account!.offline.value, isTrue);
      slot(copy, 'eevee').captured = true;
      await expectLater(saveTracker(copy), throwsA(isA<OfflineException>()));
      restoreTracker(copy);
      expect(copy.capturedTotal(), 2);

      server.offline = false;
      slot(copy, 'eevee').captured = true;
      await saveTracker(copy);
      expect(DataManager.account!.offline.value, isFalse);
      expect((await getTracker(tracker.id)).capturedTotal(), 3);
    });

    test('a save the server refuses changes nothing', () async {
      await DataManager.signIn(loginFor('42'));
      final tracker = await paldea();
      slot(tracker, 'pikachu').captured = true;
      server.failWith = 500;
      await expectLater(saveTracker(tracker), throwsA(isA<ApiException>()));
      restoreTracker(tracker);
      expect(tracker.capturedTotal(), 0);
    });

    test('looking at a Pokémon does not read unchanged lists again', () async {
      await DataManager.signIn(loginFor('42'));
      await ItemList.add(
          ListKind.forTrade, Item.fromDex(species('0025'), Game.none()));
      await countInLists('pikachu');
      final reads = server.requests.length;
      expect((await countInLists('pikachu'))[ListKind.forTrade], 1);
      expect(server.requests.length - reads, 1);
    });

    test('contact messages', () async {
      await DataManager.signIn(loginFor('42'));
      dynamic sent;
      server.other = (route, body) => sent = {route: body};
      await DataManager.account!.sendMessage('Bug', 'It broke');
      expect(sent, {
        'POST messages': {'type': 'Bug', 'body': 'It broke'}
      });
      server.failWith = 429;
      await expectLater(DataManager.account!.sendMessage('Bug', 'Again'),
          throwsA(isA<ApiException>()));
    });

    test('signing out leaves no copy of the account behind', () async {
      final data = KeyValue();
      await DataManager.start(server.api, data: data);
      await DataManager.signIn(loginFor('42'));
      await paldea();
      await getAllTrackers();
      expect(await data.all('account:'), isNotEmpty);
      await DataManager.signOut();
      expect(await data.all('account:'), isEmpty);
    });
  });

  test('a big tracker is saved in parts', () async {
    final tracker = Tracker.custom();
    final pikachu = species('0025').withForms(const []);
    for (var i = 0; i < 5100; i++) {
      tracker.pokemons.add(Item.fromDex(pikachu, Game.none()));
    }
    await DataManager.signIn(loginFor('42'));
    await saveTracker(tracker);
    expect(server.count('/changes'), 2);
    expect((await DataManager.store.open(tracker.id)).entries, hasLength(5100));
  });

  test('gender slots of a living dex are separate', () async {
    final tracker = await paldea('Living Dex');
    final female = tracker.pokemons.asFlatList().firstWhere((item) =>
        item.slug == 'pikachu' && item.genderSlot == SpriteGender.female);
    female.captured = true;
    await saveTracker(tracker);
    final again = await getTracker(tracker.id);
    expect([
      for (final item in again.pokemons.asFlatList())
        if (item.captured) item.displayName
    ], [
      'Pikachu ♀'
    ]);
  });
}
