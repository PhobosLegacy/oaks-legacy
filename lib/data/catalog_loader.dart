import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/api.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/data/file_manager.dart';
import 'package:oaks_legacy/models/flag.dart';
import 'package:oaks_legacy/models/news.dart';

/// The backend is switched off for this app on purpose.
class MaintenanceException implements Exception {}

/// The backend's answer to the start-up request.
class Bootstrap {
  Bootstrap.fromJson(Map<String, dynamic> json)
      : _catalog = json['catalog'],
        flags = Flags.fromJson(json['flags'] ?? const {}),
        news = [for (final item in json['news'] ?? []) News.fromJson(item)];

  /// Where the current catalog is.
  final Map<String, dynamic> _catalog;
  final Flags flags;
  final List<News> news;
}

/// Asks the backend for the current catalog, news and switches. When it can't
/// be reached, the answer from last time is used.
Future<Bootstrap> loadBootstrap(Api api) async {
  try {
    final Map<String, dynamic> content = await api.get('bootstrap');
    if (content['available'] != true) throw MaintenanceException();
    if (content['catalog'] == null) {
      throw Exception('No catalog has been published.');
    }
    final bootstrap = Bootstrap.fromJson(content);
    FileManager.save(kBootstrapKey, jsonEncode(content));
    return bootstrap;
  } on MaintenanceException {
    rethrow;
  } catch (_) {
    if (!FileManager.exists(kBootstrapKey)) rethrow;
    return Bootstrap.fromJson(jsonDecode(FileManager.get(kBootstrapKey)));
  }
}

/// Downloads the catalog. A catalog file never changes once published, so the
/// browser keeps it and later visits don't download it again.
Future<Catalog> loadCatalog(Bootstrap bootstrap, {http.Client? client}) async {
  final web = client ?? http.Client();
  try {
    final response = await web.get(Uri.parse(bootstrap._catalog['url']));
    if (response.statusCode != 200) {
      throw Exception('Catalog download failed (${response.statusCode}).');
    }
    // Decode explicitly: names contain accents (Pokémon, Flabébé…).
    return Catalog.fromJson(jsonDecode(utf8.decode(response.bodyBytes)),
        imagesUrl: bootstrap._catalog['images_url']);
  } finally {
    if (client == null) web.close();
  }
}
