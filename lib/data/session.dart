import 'dart:convert';

import 'package:oaks_legacy/data/file_manager.dart';

/// The account someone is signed in to on this device.
class Session {
  const Session._(this.token, this.userId, this.email, this.expires);

  final String token;
  final String userId;
  final String? email;
  final DateTime expires;

  static const _key = 'session';

  static Session? current;

  /// Reads who a login belongs to. Null when it isn't usable any more. The
  /// server checks the login itself; this only decides what to show.
  static Session? parse(String token) {
    try {
      final Map<String, dynamic> claims = jsonDecode(utf8.decode(
          base64Url.decode(base64Url.normalize(token.split('.')[1]))));
      final expires =
          DateTime.fromMillisecondsSinceEpoch((claims['exp'] as int) * 1000);
      if (expires.isBefore(DateTime.now())) return null;
      return Session._(token, '${claims['sub']}', claims['email'], expires);
    } catch (_) {
      return null;
    }
  }

  static void load() => current = parse(FileManager.get(_key));

  static void save(Session session) {
    current = session;
    FileManager.save(_key, session.token);
  }

  static void clear() {
    current = null;
    FileManager.delete(_key);
  }
}

bool get isUserLogged => Session.current != null;
