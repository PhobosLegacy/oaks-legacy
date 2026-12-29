import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oaks_legacy/components/pkm_login.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/data/file_manager.dart';
import 'package:oaks_legacy/data/key_value.dart';
import 'package:oaks_legacy/data/session.dart';
import 'package:oaks_legacy/data/sign_in.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/list_info.dart';
import 'package:oaks_legacy/screens/merge_screen.dart';
import 'package:oaks_legacy/utils/items_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_server.dart';
import 'test_utils.dart';

class FakeIdentity implements Identity {
  String? proof = 'proof';
  Object? failWith;
  bool unreachable = false;
  final List<IdentityProvider> asked = [];
  int forgotten = 0;

  @override
  bool isSetUp = true;

  @override
  Future<void> prepare() async {
    if (unreachable) throw Exception('blocked');
  }

  @override
  Future<String?> prove(IdentityProvider provider) async {
    asked.add(provider);
    if (failWith != null) throw failWith!;
    return proof;
  }

  @override
  Future<String?> returned() async => proof;

  @override
  Future<void> forget() async => forgotten++;
}

void main() {
  late FakeServer server;
  late FakeIdentity identity;

  /// What the login route answers.
  late Object? Function(dynamic body) access;

  /// How many Pokémon the merge would add.
  late int toAdd;

  setUp(() async {
    useTestCatalog();
    SharedPreferences.setMockInitialValues({});
    await FileManager.loadPreferences();
    toAdd = 1;
    access = (_) => {'authToken': loginFor('42')};
    SignIn.identity = identity = FakeIdentity();
    server = FakeServer()
      ..other = (route, body) => switch (route) {
            'POST /api/auth/access' => access(body),
            'POST sync/preview' => {
                'lists': [
                  for (final list in body['lists'])
                    {
                      'id': list['id'],
                      'kind': list['kind'],
                      'name': list['name'],
                      'action': 'merge',
                      'into': {'id': 'x', 'name': 'x', 'reason': 'personal'},
                      'add': toAdd,
                      'update': 0,
                      'conflicts': 0,
                      'unchanged': 1,
                    }
                ]
              },
            _ => throw StateError(route),
          };
    await DataManager.start(server.api, data: KeyValue());
  });

  Future<bool> accept() async => true;

  test('a Google or Apple login becomes a login of the backend', () async {
    dynamic sent;
    access = (body) {
      sent = body;
      return {'authToken': loginFor('42')};
    };
    expect(await SignIn.start(IdentityProvider.apple, accept), isTrue);
    expect(sent, {'idToken': 'proof', 'platform': 'web', 'language': 'en'});
    final request = server.requests.first;
    expect(request.headers['x-app-key'], 'oaks');
    expect(request.headers.containsKey('Authorization'), isFalse);
    expect(isUserLogged, isTrue);
    expect(identity.forgotten, 1);
  });

  test('changing your mind is not an error', () async {
    identity.proof = null;
    expect(await SignIn.start(IdentityProvider.google, accept), isFalse);
    expect(server.requests, isEmpty);
  });

  test('a refused login leaves the device as it was', () async {
    server.failWith = 403;
    await expectLater(SignIn.start(IdentityProvider.google, accept),
        throwsA(anything));
    expect(isUserLogged, isFalse);
    expect(DataManager.account, isNull);
    expect(identity.forgotten, 1);
  });

  test('terms this version cannot show stop the login', () async {
    access = (_) =>
        {'code': 'TERMS_ACCEPTANCE_REQUIRED', 'requiredTermsVersion': '1'};
    await expectLater(
        SignIn.start(IdentityProvider.google, accept),
        throwsA(predicate((e) => '$e'.contains('terms'))));
    expect(isUserLogged, isFalse);
  }, skip: kTermsUrl.isNotEmpty);

  // Run with --dart-define=TERMS_URL=https://example.com
  test('accepting the terms continues the login', () async {
    dynamic accepted;
    access = (_) => accepted == null
        ? {'code': 'TERMS_ACCEPTANCE_REQUIRED', 'requiredTermsVersion': '3'}
        : {'authToken': loginFor('42')};
    final others = server.other!;
    server.other = (route, body) => route == 'POST /api/legal/consent'
        ? accepted = body
        : others(route, body);
    expect(await SignIn.start(IdentityProvider.google, () async => false),
        isFalse);
    expect(isUserLogged, isFalse);
    expect(await SignIn.start(IdentityProvider.google, accept), isTrue);
    expect(accepted['termsVersion'], '3');
  }, skip: kTermsUrl.isEmpty);

  test('coming back from Google finishes once', () async {
    FileManager.save('signing_in', 'google');
    expect(SignIn.isReturning, isTrue);
    expect(await SignIn.resume(accept), isTrue);
    expect(SignIn.isReturning, isFalse);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openPanel(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: Align(
                alignment: Alignment.topLeft, child: PkmAccountIcon()))));
    await tester.tap(find.byType(PkmAccountIcon));
    await settle(tester);
  }

  testWidgets('signing in, then being offered the data on the device',
      (tester) async {
    await ItemList.add(
        ListKind.collection, Item.fromDex(species('0025'), Game.none()));
    await openPanel(tester);
    await tester.tap(find.text('Continue with Google'));
    await settle(tester);
    expect(identity.asked, [IdentityProvider.google]);
    expect(find.byType(MergeScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('no offer when the account already has it all', (tester) async {
    toAdd = 0;
    await ItemList.add(
        ListKind.collection, Item.fromDex(species('0025'), Game.none()));
    await openPanel(tester);
    await tester.tap(find.text('Continue with Apple'));
    await settle(tester);
    expect(isUserLogged, isTrue);
    expect(find.byType(MergeScreen), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('says what went wrong and allows another try', (tester) async {
    identity.failWith = Exception('Your browser blocked the window.');
    await openPanel(tester);
    await tester.tap(find.text('Continue with Google'));
    await settle(tester);
    expect(find.text('Your browser blocked the window.'), findsOneWidget);
    identity.failWith = null;
    await tester.tap(find.text('Continue with Google'));
    await settle(tester);
    expect(isUserLogged, isTrue);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('can retry when the sign-in service cannot be reached',
      (tester) async {
    identity.unreachable = true;
    await openPanel(tester);
    expect(find.text("Couldn't reach the sign-in service."), findsOneWidget);
    await tester.tap(find.text('Continue with Google'));
    await settle(tester);
    expect(identity.asked, isEmpty);
    identity.unreachable = false;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    await tester.tap(find.text('Continue with Google'));
    await settle(tester);
    expect(isUserLogged, isTrue);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a build without Firebase says so', (tester) async {
    identity.isSetUp = false;
    await openPanel(tester);
    expect(
        find.text("Signing in isn't set up in this version."), findsOneWidget);
  });
}
