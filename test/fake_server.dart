import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oaks_legacy/data/api.dart';
import 'package:oaks_legacy/data/data_store.dart';
import 'package:oaks_legacy/data/device_store.dart';
import 'package:oaks_legacy/data/key_value.dart';
import 'package:oaks_legacy/data/server_store.dart';
import 'package:oaks_legacy/models/list_info.dart';
import 'package:oaks_legacy/models/preferences.dart';

/// A login the app can read. The real one is made and checked by the backend.
String loginFor(String user, {Duration valid = const Duration(days: 1)}) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final exp = DateTime.now().add(valid).millisecondsSinceEpoch ~/ 1000;
  return '${part({})}.${part({
        'sub': user,
        'email': '$user@example.com',
        'exp': exp
      })}.x';
}

/// The backend's list routes over an in-memory store, with its answers and
/// status codes.
class FakeServer {
  final store = DeviceStore(KeyValue());
  final List<http.Request> requests = [];
  bool offline = false;

  /// Answers this status instead, for example 500 or 401.
  int? failWith;

  /// Answers other routes, such as the merge.
  Object? Function(String route, dynamic body)? other;

  late final Api api = Api(client: MockClient(_answer));

  ServerStore device() =>
      ServerStore(api.as(loginFor('42')), KeyValue(), '42');

  int count(String route) =>
      requests.where((r) => '${r.method} ${r.url.path}'.contains(route)).length;

  Future<http.Response> _answer(http.Request request) async {
    requests.add(request);
    if (offline) throw http.ClientException('no connection');
    http.Response reply(Object? content, [int status = 200]) =>
        http.Response.bytes(
            utf8.encode(jsonEncode({'content': content})), status);
    if (failWith != null) return reply('Broken', failWith!);
    final path = request.url.path.replaceFirst('/api/poke/', '');
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    final parts = path.split('/');
    try {
      switch ((request.method, parts)) {
        case ('GET', ['me']):
          return reply((await store.preferences()).toJson());
        case ('PATCH', ['me']):
          await store.savePreferences(Preferences.fromJson(body));
          return reply(body);
        case ('GET', ['lists']):
          return reply([for (final l in await store.lists()) l.toJson()]);
        case ('POST', ['lists']):
          return reply((await store.create(
                  ListInfo.fromJson({...body, 'revision': 1, 'caught': 0, 'entries': 0})))
              .toJson());
        case ('GET', ['lists', final id]):
          final (:info, :entries) = await store.open(id);
          return reply({...info.toJson(), 'items': entries});
        case ('POST', ['lists', final id, 'changes']):
          return reply((await store.change(id, body['revision'],
                  upsert: (body['upsert'] as List).cast(),
                  remove: (body['remove'] as List).cast()))
              .toJson());
        case ('PATCH', ['lists', final id]):
          return reply((await store.update(id,
                  completed: body['completed'] ?? false,
                  seenCatalogVersion: body['seen_catalog_version']))
              .toJson());
        case ('DELETE', ['lists', final id]):
          await store.delete(id);
          return http.Response('', 204);
        case _:
          return reply(other!('${request.method} $path', body));
      }
    } on ListChangedException {
      return reply('This list changed on another device. Reload it.', 409);
    }
  }
}
