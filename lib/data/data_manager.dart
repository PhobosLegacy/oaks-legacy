import 'package:flutter/foundation.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/api.dart';
import 'package:oaks_legacy/data/data_store.dart';
import 'package:oaks_legacy/data/device_store.dart';
import 'package:oaks_legacy/data/key_value.dart';
import 'package:oaks_legacy/data/server_store.dart';
import 'package:oaks_legacy/data/session.dart';

/// Decides where data lives: in the account when signed in, otherwise on this
/// device. The device's own data stays put while someone is signed in, and is
/// back after signing out.
class DataManager {
  static late DeviceStore device;

  /// Null when logged out.
  static ServerStore? account;

  static late KeyValue _data;
  static late Api _api;

  /// Without a login, for signing in.
  static Api get api => _api;

  static DataStore get store => account ?? device;

  /// Changes when someone signs in or out, or the connection is lost.
  static final ValueNotifier<int> changes = ValueNotifier(0);
  static void _changed() => changes.value++;

  /// Opens the right store and loads the preferences.
  static Future<void> start(Api api, {KeyValue? data}) async {
    _api = api;
    _data = data ?? KeyValue();
    device = DeviceStore(_data);
    Session.load();
    final session = Session.current;
    if (session == null) return _useDevice();
    try {
      await _useAccount(session);
    } on ApiException catch (error) {
      if (error.status != 401 && error.status != 403) rethrow;
      Session.clear();
      await _useDevice();
    }
  }

  static Future<void> _useDevice() async {
    account?.offline.removeListener(_changed);
    account = null;
    kPreferences = await device.preferences();
    _changed();
  }

  static Future<void> _useAccount(Session session) async {
    final store = ServerStore(_api.as(session.token), _data, session.userId);
    kPreferences = await store.preferences();
    account?.offline.removeListener(_changed);
    account = store..offline.addListener(_changed);
    _changed();
  }

  /// Called with the login the backend returned.
  static Future<void> signIn(String token) async {
    final session = Session.parse(token);
    if (session == null) throw Exception('That sign-in is no longer valid.');
    await _useAccount(session);
    Session.save(session);
    _changed();
  }

  /// Also removes the account's copy from this device.
  static Future<void> signOut() async {
    final leaving = account;
    Session.clear();
    await _useDevice();
    await leaving?.forget();
  }

  /// After a merge, which can add trainer names.
  static Future<void> reload() async {
    kPreferences = await store.preferences();
    _changed();
  }

  static Future<void> savePreferences() => store.savePreferences(kPreferences);
}
