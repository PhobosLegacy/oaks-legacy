import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/api.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/data/catalog_loader.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/data/file_manager.dart';

/// What the start screen should show once the app has loaded.
enum AppStart { ready, maintenance }

/// Loads everything the app needs before the home menu can be used.
Future<AppStart> startApp() async {
  await FileManager.loadPreferences();
  final api = Api();
  final data = DataManager.start(api);
  // Maintenance mode returns before awaiting it; don't report that as an
  // unhandled error. Awaiting it below still throws if it failed.
  data.ignore();
  try {
    final bootstrap = await loadBootstrap(api);
    kFlags = bootstrap.flags;
    kNews = bootstrap.news;
    Catalog.current = await loadCatalog(bootstrap);
  } on MaintenanceException {
    return AppStart.maintenance;
  }
  kPokedex = Catalog.current.pokedex;
  await data;
  return AppStart.ready;
}
