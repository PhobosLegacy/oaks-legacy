import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/data/file_manager.dart';
import 'package:oaks_legacy/data/key_value.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/list_info.dart';
import 'package:oaks_legacy/screens/merge_screen.dart';
import 'package:oaks_legacy/utils/items_manager.dart';
import 'package:oaks_legacy/utils/trackers_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_server.dart';
import 'test_utils.dart';

void main() {
  late FakeServer server;
  dynamic applied;

  /// Suggests merging the tracker into one with the same dex, with 2 conflicts.
  Object? answer(String route, dynamic body) {
    if (route == 'POST sync/apply') {
      applied = body;
      return {'lists': []};
    }
    expect(route, 'POST sync/preview');
    return {
      'lists': [
        for (final list in body['lists'])
          {
            'id': list['id'],
            'kind': list['kind'],
            'name': list['name'],
            'action': switch (list['into']) {
              'skip' => 'skip',
              'new' => 'create',
              _ => 'merge'
            },
            'into': list['into'] != null
                ? null
                : {
                    'id': 'x',
                    'name': 'Online',
                    'reason':
                        list['kind'] == 'tracker' ? 'same_dex' : 'personal'
                  },
            'add': list['into'] == 'skip' ? 0 : 1,
            'update': list['keep'] == 'device' ? 2 : 0,
            'conflicts':
                list['kind'] == 'tracker' && list['into'] == null ? 2 : 0,
            'unchanged': 0,
          }
      ]
    };
  }

  setUp(() async {
    useTestCatalog();
    applied = null;
    SharedPreferences.setMockInitialValues({});
    await FileManager.loadPreferences();
    server = FakeServer()..other = answer;
    await DataManager.start(server.api, data: KeyValue());
  });

  Future<void> open(WidgetTester tester) async {
    // Tall enough to have every card on screen.
    tester.view.physicalSize = const Size(1200, 3600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () => openMerge(context),
                child: const Text('open')))));
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  testWidgets('shows what happens, follows choices and then applies them',
      (tester) async {
    final tracker =
        await createTracker('Mine', 'Pokemon Scarlet', 'Regional', 'Basic');
    tracker.pokemons.first.captured = true;
    await saveTracker(tracker);
    await ItemList.add(
        ListKind.collection, Item.fromDex(species('0025'), Game.none()));
    await DataManager.signIn(loginFor('42'));

    await open(tester);
    expect(find.text('Into your tracker "Online": 1 new.'), findsOneWidget);
    expect(find.text('Into your Collection list: 1 new.'), findsOneWidget);

    await tester.tap(find.text("This device's"));
    await settle(tester);
    expect(find.text('Into your tracker "Online": 1 new, 2 updated.'),
        findsOneWidget);

    await tester.tap(find.text('Keep separate'));
    await settle(tester);
    expect(find.text('New tracker in your account with 1 logged Pokémon.'),
        findsOneWidget);

    await tester.tap(find.text('Skip').first);
    await settle(tester);
    expect(find.text('Stays on this device only.'), findsOneWidget);

    await tester.tap(find.text('Add to my account'));
    await settle(tester);
    expect(find.byType(MergeScreen), findsNothing);
    final lists = applied['lists'] as List;
    expect(lists.where((l) => l['into'] == 'skip'), hasLength(1));
    // Nothing leaves the device.
    expect(await DataManager.device.export(), hasLength(2));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a failure adds nothing and can be tried again', (tester) async {
    await createTracker('Mine', 'Pokemon Scarlet', 'Regional', 'Basic');
    await DataManager.signIn(loginFor('42'));
    server.offline = true;
    await open(tester);
    expect(find.text("You're offline."), findsOneWidget);
    server.offline = false;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('Add to my account'), findsOneWidget);
    expect(applied, isNull);
  });

  testWidgets('says so when the device has nothing', (tester) async {
    await DataManager.signIn(loginFor('42'));
    await open(tester);
    expect(find.text('There is nothing on this device to add.'),
        findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}

/// The loading ball never stops turning, so pumpAndSettle can't be used.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
