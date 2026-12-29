import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/api.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/data/catalog_loader.dart';
import 'package:oaks_legacy/data/file_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_utils.dart';

void main() {
  final file = jsonEncode(catalogJson());
  const where = {
    'version': 11,
    'url': 'https://files.test/6.json',
    'images_url': imagesUrl
  };

  http.Response json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);

  /// [bootstrap] answers the backend; the catalog file is always there.
  MockClient web(http.Response Function(http.Request) bootstrap) =>
      MockClient((request) async => request.url.host == 'files.test'
          ? http.Response.bytes(utf8.encode(file), 200)
          : bootstrap(request));

  Future<Catalog> open(MockClient client) async =>
      loadCatalog(await loadBootstrap(Api(client: client)), client: client);

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await FileManager.loadPreferences();
  });

  test('asks the backend as the oaks app, then opens that catalog', () async {
    final catalog = await open(web((request) {
      expect(request.url.path, '/api/poke/bootstrap');
      expect(request.headers['x-app-key'], 'oaks');
      expect(request.headers, contains('x-api-key'));
      return json({
        'success': true,
        'content': {'available': true, 'catalog': where}
      });
    }));
    expect(catalog.version, 11);
    expect(catalog.notAvailable, startsWith(imagesUrl));
    expect(jsonDecode(FileManager.get(kBootstrapKey))['catalog'], where);
  });

  test('opens the last catalog when the backend is down', () async {
    FileManager.save(kBootstrapKey, jsonEncode({'catalog': where}));
    final catalog = await open(web((_) => http.Response('', 503)));
    expect(catalog.version, 11);
  });

  test('news and switches come with it', () async {
    final bootstrap = await loadBootstrap(Api(
        client: web((_) => json({
              'content': {
                'available': true,
                'catalog': where,
                'flags': {'news': true, 'contact': false, 'export': true},
                'news': [
                  {'id': 1, 'body': 'Hi', 'published_at': '2026-12-01T10:00:00Z'}
                ]
              }
            }))));
    expect(bootstrap.flags.contact, isFalse);
    expect(bootstrap.flags.export, isTrue);
    expect(bootstrap.news.single.news, 'Hi');
  });

  test('fails when there is nothing to fall back on', () {
    expect(open(web((_) => http.Response('', 503))),
        throwsException);
  });

  test('maintenance is never hidden by the saved catalog', () {
    FileManager.save(kBootstrapKey, jsonEncode({'catalog': where}));
    expect(
        open(web((_) => json({
                  'content': {'available': false, 'catalog': null}
                }))),
        throwsA(isA<MaintenanceException>()));
  });
}
