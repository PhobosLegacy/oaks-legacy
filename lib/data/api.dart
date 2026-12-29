import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:oaks_legacy/constants.dart';

/// The backend answered with an error, already worded for people.
class ApiException implements Exception {
  const ApiException(this.status, this.message);

  final int status;
  final String message;

  @override
  String toString() => switch (status) {
        401 => 'Your sign-in has expired. Sign in again.',
        >= 500 => 'The server has a problem. Try again in a moment.',
        _ => message,
      };
}

/// The backend couldn't be reached.
class OfflineException implements Exception {
  const OfflineException([this.message = "You're offline."]);

  final String message;

  @override
  String toString() => message;
}

/// Calls the backend as the Oak's Legacy app.
class Api {
  Api({http.Client? client, this.token}) : _web = client ?? http.Client();

  final http.Client _web;

  /// The account's login. Null when logged out.
  final String? token;

  /// Paths are the app's own routes. One that starts with a slash is shared
  /// with the other apps, for example /api/auth/access.
  Api as(String? token) => Api(client: _web, token: token);

  Future<dynamic> get(String path) => _send('GET', path);
  Future<dynamic> post(String path, Object body,
          {Duration timeout = const Duration(seconds: 20)}) =>
      _send('POST', path, body, timeout);
  Future<dynamic> patch(String path, Object body) => _send('PATCH', path, body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(String method, String path,
      [Object? body, Duration timeout = const Duration(seconds: 20)]) async {
    final request = http.Request(
        method,
        Uri.parse(
            path.startsWith('/') ? '$kApiUrl$path' : '$kApiUrl/api/poke/$path'))
      ..headers.addAll({
        'x-api-key': kApiKey,
        'x-app-key': kAppKey,
        if (token != null) 'Authorization': 'Bearer $token',
      });
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.bodyBytes = utf8.encode(jsonEncode(body));
    }
    final http.Response response;
    try {
      response = await http.Response.fromStream(
              await _web.send(request).timeout(timeout))
          .timeout(timeout);
    } on http.ClientException {
      throw const OfflineException();
    } on TimeoutException {
      throw const OfflineException('The server took too long to answer.');
    }
    dynamic content;
    try {
      if (response.bodyBytes.isNotEmpty) {
        content = jsonDecode(utf8.decode(response.bodyBytes))['content'];
      }
    } catch (_) {
      // An error page from something in between; the status says enough.
    }
    if (response.statusCode >= 300) {
      throw ApiException(response.statusCode, '${content ?? 'Request failed'}');
    }
    return content;
  }
}
