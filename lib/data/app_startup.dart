import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:oaks_legacy/components/pkm_login.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/models/pokemon.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:universal_html/html.dart' as html;

/// What the start screen should show once the app has loaded.
class AppStart {
  const AppStart({this.maintenance = false, this.resetCode});

  final bool maintenance;

  /// Set when the page was opened from a password-reset email link.
  final String? resetCode;
}

/// Downloads the Pokédex from Supabase storage, so data updates there reach
/// users without a new app release.
Future<String> _downloadPokedex() async {
  final response = await http.get(Uri.parse(kServerPokedexLocation));
  if (response.statusCode != 200) {
    throw Exception('Pokédex download failed (${response.statusCode}).');
  }
  // Decode explicitly: names contain accents (Pokémon, Flabébé…).
  return utf8.decode(response.bodyBytes);
}

/// Loads everything the app needs before the home menu can be used.
///
/// The Pokédex download starts straight away, and the other network calls
/// run side by side once preferences and Supabase are ready.
Future<AppStart> startApp() async {
  final pokedexFile = _downloadPokedex();
  // Maintenance mode returns before awaiting it; don't report that as an
  // unhandled error. Awaiting it below still throws if it failed.
  pokedexFile.ignore();

  // Shared Preferences and Supabase.
  await DataManager.start();

  final auth = Supabase.instance.client.auth;
  if (auth.currentSession != null && auth.currentUser != null) {
    logUser(auth.currentUser!.id);
  }

  await Future.wait<dynamic>([
    DataManager.setUserPreferences(),
    DataManager.setSystemFlags(),
    DataManager.getNews(),
  ]);

  if (kFlags.underMaintenance == true) {
    return const AppStart(maintenance: true);
  }

  kPokedex = await Pokemon.createPokedex(await pokedexFile);

  final url = html.window.location.href;
  if (url.contains('code=') && !url.contains('signup=complete')) {
    return AppStart(resetCode: Uri.parse(url).queryParameters['code']);
  }
  return const AppStart();
}
