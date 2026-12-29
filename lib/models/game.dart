import 'package:flutter/material.dart';
import 'package:oaks_legacy/data/catalog.dart';

class Game extends Dex {
  Game(
      {required super.name,
      required super.dex,
      required this.number,
      required this.notes,
      required this.shinyLocked,
      this.isMain = false,
      this.since = 1})
      : super();

  /// For a Pokémon that isn't tied to a dex.
  Game.none()
      : number = '',
        notes = '',
        shinyLocked = '',
        isMain = false,
        since = 1,
        super(name: 'Unknown', dex: '');

  final String number;
  final String notes;
  final String shinyLocked;

  /// A tracker shows this form first, when the dex has more than one of the
  /// species. Without one, it is the first form listed.
  final bool isMain;

  /// The catalog version that added this entry to the dex.
  final int since;

  static Color gameColor(String gameName) {
    if (gameName == 'Custom') return const Color.fromARGB(255, 35, 8, 77);
    return Catalog.current.game(gameName)?.color ?? Colors.black;
  }

  /// Colour for the note on a dex entry, or null when it has none of its own.
  static Color? noteColor(Game entry) {
    switch (entry.notes) {
      case "Trade Only":
        return const Color.fromARGB(255, 115, 109, 115);
      case "Event":
        return const Color.fromARGB(255, 199, 72, 210);
      default:
        return Catalog.current.exclusiveGame(entry.name, entry.notes)?.color;
    }
  }
}

class Dex {
  Dex({required this.name, required this.dex});

  final String name;
  final String dex;

  /// Games a tracker can be made for.
  static List<String> availableGames() => [
        for (final game in Catalog.current.games)
          if (game.isSelectable) game.name
      ];

  static List<String> allGames() =>
      [for (final game in Catalog.current.games) game.name];

  static List<String> availableDex(String game) => [
        for (final dex in Catalog.current.game(game)?.dexes ?? <CatalogDex>[])
          if (dex.isSelectable) dex.name
      ];

  static List<String> availableTrackerType(String game, String dex) =>
      Catalog.current.dex(game, dex)?.trackerTypes ?? const [];
}
