import 'package:flutter/services.dart';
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

/// Loads everything the app needs before the home menu can be used.
///
/// The Pokédex file starts loading straight away, and the network calls
/// run side by side once preferences and Supabase are ready.
Future<AppStart> startApp() async {
  final pokedexFile = rootBundle.loadString(kPokedexFileLocation);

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
