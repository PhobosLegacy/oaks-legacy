import 'package:collection/collection.dart';
import 'package:flutter/painting.dart';
import 'package:oaks_legacy/models/breeding.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/evolution.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/gender_ratio.dart';
import 'package:oaks_legacy/models/pokemon.dart';
import 'package:oaks_legacy/models/sprite.dart';
import 'package:oaks_legacy/models/weakness.dart';

/// How a dex turns into a tracker.
enum TrackerLayout { grouped, flat, flatWithParent }

class CatalogGame {
  CatalogGame._(this.slug, this.name, this.versionGroup, this.color,
      this.image, this.isSelectable, this.dexes);

  final String slug;
  final String name;
  final String? versionGroup;
  final Color? color;
  final String? image;
  final bool isSelectable;
  final List<CatalogDex> dexes;
}

class CatalogDex {
  CatalogDex._(this.slug, this.name, this.trackerTypes, this.layout,
      this.isSelectable, this._forms);

  final String slug;
  final String name;
  final List<String> trackerTypes;
  final TrackerLayout layout;
  final bool isSelectable;
  final Set<String> _forms;
}

/// The published game data: Pokémon, games, dexes, evolutions and images.
class Catalog {
  Catalog._({
    required this.version,
    required this.imagesUrl,
    required this.pokedex,
    required this.games,
    required this.evolutions,
    required this._images,
    required this._balls,
    required this._types,
    required this.abilities,
    required this._ballSlugs,
  })  : _games = {for (final game in games) game.name.toLowerCase(): game},
        _gamesBySlug = {for (final game in games) game.slug: game},
        _abilitySlugs = {
          for (final MapEntry(:key, :value) in abilities.entries) value: key
        } {
    void index(Pokemon pokemon) {
      if (!pokemon.isGroup) _forms.putIfAbsent(pokemon.slug, () => pokemon);
      pokemon.forms.forEach(index);
    }

    pokedex.forEach(index);
  }

  /// Set once at start-up.
  static Catalog current = Catalog._(
    version: 0,
    imagesUrl: '',
    pokedex: const [],
    games: const [],
    evolutions: const [],
    images: const {},
    balls: const {},
    types: const {},
    abilities: const {},
    ballSlugs: const {},
  );

  final int version;
  final String imagesUrl;
  final List<Pokemon> pokedex;
  final List<CatalogGame> games;
  final List<Evolution> evolutions;

  final Map<String, String> _images;
  final Map<String, String> _balls;
  final Map<String, String> _ballSlugs;
  final Map<String, String> _types;
  final Map<String, CatalogGame> _games;
  final Map<String, CatalogGame> _gamesBySlug;

  /// Ability names by slug.
  final Map<String, String> abilities;
  final Map<String, String> _abilitySlugs;
  final Map<String, Pokemon> _forms = {};

  /// The form with this slug. Null when a newer catalog added it.
  Pokemon? form(String slug) => _forms[slug];

  CatalogGame? gameBySlug(String? slug) => _gamesBySlug[slug];

  String? abilitySlug(String name) => _abilitySlugs[name];

  CatalogDex? dexBySlug(String? game, String? dex) =>
      _gamesBySlug[game]?.dexes.firstWhereOrNull((d) => d.slug == dex);

  /// Whether a form belongs to a dex, all by slug.
  bool isInDex(String form, String game, String dex) =>
      dexBySlug(game, dex)?._forms.contains(form) ?? false;

  CatalogGame? game(String name) => _games[name.toLowerCase()];

  CatalogDex? dex(String game, String dex) =>
      this.game(game)?.dexes.firstWhereOrNull((d) => d.name == dex);

  /// The game an "… Exclusive" note on an entry of [game] is about.
  CatalogGame? exclusiveGame(String game, String note) {
    const suffix = ' Exclusive';
    if (!note.endsWith(suffix)) return null;
    final wanted = note.substring(0, note.length - suffix.length);
    final group = this.game(game)?.versionGroup;
    if (group == null) return null;
    return games.firstWhereOrNull((g) =>
        g.versionGroup == group &&
        (g.name == wanted || g.name.endsWith(' $wanted')));
  }

  /// "great-ball" is PokeballType.greatBall.
  static String _ballKey(String slug) => slug.replaceAll('-', '');

  static final _ballsByKey = {
    for (final ball in PokeballType.values) ball.name.toLowerCase(): ball
  };

  PokeballType? ballBySlug(String? slug) =>
      slug == null ? null : _ballsByKey[_ballKey(slug)];

  String? ballSlug(PokeballType ball) => _ballSlugs[ball.name.toLowerCase()];

  // ---------------------------------------------------------------- images

  String url(String path) => '$imagesUrl$path';

  /// An image with a fixed code, such as "methods/egg".
  String image(String code) => url(_images[code] ?? _images['not-available']!);

  String get notAvailable => image('not-available');

  String gameImage(String name) {
    final path = game(name)?.image;
    return path == null ? image('background/colored_ball') : url(path);
  }

  String typeImage(PokemonType type) {
    final path = _types[type.name];
    return path == null ? notAvailable : url(path);
  }

  String ballImage(PokeballType ball) {
    final path = _balls[ball.name.toLowerCase()];
    return path == null ? image('balls/undefined') : url(path);
  }

  // --------------------------------------------------------------- parsing

  /// Tracker type names by code.
  static const trackerTypes = {
    'basic': 'Basic',
    'shiny': 'Shiny',
    'living': 'Living Dex',
    'shiny_living': 'Shiny Living Dex',
    'others': 'Others',
  };

  static const _availability = {
    'trade_only': 'Trade Only',
    'event': 'Event',
    'announced': 'Announced',
  };

  factory Catalog.fromJson(Map<String, dynamic> json,
      {required String imagesUrl}) {
    List<Map<String, dynamic>> rows(String key) =>
        (json[key] as List).cast<Map<String, dynamic>>();

    final gameNames = {for (final g in rows('games')) g['slug']: g['name']};
    final dexes = <String, List<CatalogDex>>{};
    final entries = <String, List<Game>>{};
    for (final dex in rows('pokedexes')) {
      final String gameName = gameNames[dex['game']]!;
      dexes.putIfAbsent(dex['game'], () => []).add(CatalogDex._(
            dex['slug'],
            dex['name'],
            [
              for (final type in dex['tracker_types'])
                trackerTypes[type] ?? '$type'
            ],
            switch (dex['tracker_layout']) {
              'flat' => TrackerLayout.flat,
              'flat_with_parent' => TrackerLayout.flatWithParent,
              _ => TrackerLayout.grouped,
            },
            dex['is_selectable'],
            {for (final entry in dex['entries']) entry['form']},
          ));
      for (final entry in dex['entries']) {
        final exclusive = gameNames[entry['exclusive_game']];
        entries.putIfAbsent(entry['form'], () => []).add(Game(
              name: gameName,
              dex: dex['name'],
              number: entry['number'] ?? '',
              notes: exclusive != null
                  ? '${_shortName(exclusive)} Exclusive'
                  : _availability[entry['availability']] ?? '',
              shinyLocked:
                  entry['shiny_locked'] == true ? 'LOCKED' : 'UNLOCKED',
              isMain: entry['main'] == true,
              since: entry['since'] ?? 1,
            ));
      }
    }

    return Catalog._(
      version: json['version'],
      imagesUrl: imagesUrl,
      pokedex: _buildPokedex(json, rows, entries),
      games: [
        for (final game in rows('games'))
          CatalogGame._(
            game['slug'],
            game['name'],
            game['version_group'],
            _color(game['accent_color']),
            game['image'],
            game['is_selectable'],
            dexes[game['slug']] ?? const [],
          ),
      ],
      evolutions: rows('evolutions').map(Evolution.fromCatalog).toList(),
      images: {for (final i in rows('images')) i['code']: i['path']},
      balls: {
        for (final ball in rows('balls'))
          if (ball['image'] != null)
            _ballKey(ball['slug']): ball['image'],
      },
      ballSlugs: {
        for (final ball in rows('balls')) _ballKey(ball['slug']): ball['slug'],
      },
      types: {
        for (final type in rows('types'))
          if (type['image'] != null) type['code']: type['image'],
      },
      abilities: {for (final a in rows('abilities')) a['slug']: a['name']},
    );
  }

  static String _shortName(String game) =>
      game.replaceFirst(RegExp(r"^(Pokemon|Let's Go) "), '');

  static Color? _color(String? hex) => hex == null
      ? null
      : Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

  static List<Pokemon> _buildPokedex(
      Map<String, dynamic> json,
      List<Map<String, dynamic>> Function(String) rows,
      Map<String, List<Game>> entries) {
    final abilities = {for (final a in rows('abilities')) a['slug']: a['name']};
    final eggGroups = {
      for (final g in rows('egg_groups')) g['slug']: g['name']
    };
    final roots = <String, List<Map<String, dynamic>>>{};
    final children = <String, List<Map<String, dynamic>>>{};
    for (final form in rows('forms')) {
      final parent = form['parent'];
      (parent == null
              ? roots.putIfAbsent(form['species'], () => [])
              : children.putIfAbsent(parent, () => []))
          .add(form);
    }

    final pokedex = <Pokemon>[];
    for (final species in rows('species')) {
      Pokemon build(Map<String, dynamic> form) {
        final pokemon = _pokemon(form, species, abilities, eggGroups,
            entries[form['slug']] ?? const []);
        final nested = (children[form['slug']] ?? const []).map(build).toList();
        // A form with variants of its own is listed first among them.
        return nested.isEmpty
            ? pokemon
            : pokemon.withForms([pokemon, ...nested]);
      }

      final own = roots[species['slug']] ?? const [];
      if (own.isEmpty) continue;
      if (own.length == 1) {
        pokedex.add(build(own.single));
        continue;
      }
      // Alcremie and Urshifu have no base form, only equal ones. An entry for
      // the species groups them.
      final first = own.firstWhereOrNull((f) => f['is_default'] == true);
      pokedex.add(_pokemon(first ?? own.first, species, abilities, eggGroups,
              entries[(first ?? own.first)['slug']] ?? const [],
              isGroup: true)
          .withForms(own.map(build).toList()));
    }
    return pokedex;
  }

  static Pokemon _pokemon(
      Map<String, dynamic> form,
      Map<String, dynamic> species,
      Map<dynamic, dynamic> abilities,
      Map<dynamic, dynamic> eggGroups,
      List<Game> games,
      {bool isGroup = false}) {
    final num? height = form['height_m'];
    final num? weight = form['weight_kg'];
    final num? female = form['female_percent'];
    final matchups =
        (form['matchups'] as Map<String, dynamic>? ?? const {}).entries;
    List<String> weakTo(num multiplier) => [
          for (final m in matchups)
            if (m.value == multiplier) m.key
        ];
    final types = (form['types'] as List)
        .map((t) => PokemonType.values.byName(t))
        .toList();
    return Pokemon(
      ref: isGroup ? species['slug'] : form['slug'],
      slug: form['slug'],
      isGroup: isGroup,
      number: '${species['number']}'.padLeft(4, '0'),
      generation: '${species['generation']}',
      name: form['name'],
      formName: isGroup ? '' : form['form_name'] ?? '',
      species: form['genus'] ?? '',
      height: height == null
          ? ''
          : '${_decimal(height)}m${form['height_is_minimum'] == true ? '+' : ''}',
      weight: weight != null
          ? '${_decimal(weight)}kg'
          : form['height_is_minimum'] == true
              ? '???? kg'
              : '',
      type1: types.first,
      type2: types.elementAtOrNull(1),
      sprites: [
        for (final s in form['sprites'] ?? const []) Sprite.fromCatalog(s)
      ],
      games: games,
      weakness: Weakness(
        none: weakTo(0),
        quarter: weakTo(0.25),
        half: weakTo(0.5),
        double: weakTo(2),
        quadruple: weakTo(4),
      ),
      abilities: [for (final a in form['abilities'] ?? const []) abilities[a]!],
      hiddenAbility: abilities[form['hidden_ability']] ?? '',
      breeding: Breeding(
        groups: [for (final g in form['egg_groups'] ?? const []) eggGroups[g]!],
        cycles: '${form['hatch_cycles'] ?? ''}',
      ),
      genderRatio: GenderRatio(
        male: female == null ? '0' : _plain(100 - female),
        female: female == null ? '0' : _plain(female),
        genderless: female == null ? '100' : '0',
      ),
    );
  }

  /// 7 -> "7.0", 0.35 -> "0.35".
  static String _decimal(num value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(1) : '$value';

  /// 50.0 -> "50", 12.5 -> "12.5".
  static String _plain(num value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';
}
