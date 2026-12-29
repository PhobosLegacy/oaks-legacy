import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/list_info.dart';
import 'package:oaks_legacy/models/pokemon.dart';
import 'package:uuid/uuid.dart';

/// One Pokémon in a tracker or list, as the screens show it.
class Item {
  /// Identifies this entry wherever it is saved.
  String id;

  /// The catalog entry it came from, and the form it stands for.
  final String ref;
  final String slug;

  final String name;
  final String formName;
  String number;
  final String natDexNumber;
  final PokemonType type1;
  final PokemonType? type2;
  final List<Item> forms;
  final Game game;

  /// Set when a living dex wants a male and a female: which one this is.
  SpriteGender genderSlot;

  /// The tracker it was sent to the collection from.
  String? sourceList;

  /// The name to show without a nickname, such as "Pikachu ♀".
  String label;
  String nickname;
  PokemonGender gender;
  String ability;
  PokeballType ball;
  String level;
  bool captured;
  String catchDate;
  String originalLocation;
  String currentLocation;
  String trainerName;
  CaptureMethod capturedMethod;
  List<PokemonAttributes> attributes;

  /// Saved values this version of the app has no name for, such as a new
  /// ball. They are saved again as they were.
  Entry _unknown = const {};

  /// What this entry looks like before anyone changes it.
  Entry? _untouched;

  Item.fromDex(Pokemon dexPokemon, Game gameSelected,
      {bool useGameDexNumber = false})
      : id = newId(),
        ref = dexPokemon.ref,
        slug = dexPokemon.slug,
        name = dexPokemon.name,
        formName = dexPokemon.formName,
        number = (useGameDexNumber) ? gameSelected.number : dexPokemon.number,
        natDexNumber = dexPokemon.number,
        label = dexPokemon.name,
        nickname = '',
        genderSlot = SpriteGender.both,
        type1 = dexPokemon.type1,
        type2 = dexPokemon.type2,
        forms = [
          for (final form in dexPokemon.forms)
            Item.fromDex(form, gameSelected, useGameDexNumber: useGameDexNumber)
        ],
        gender = (dexPokemon.genderRatio.genderless == "100")
            ? PokemonGender.genderless
            : (dexPokemon.genderRatio.female == "100")
                ? PokemonGender.femaleOnly
                : (dexPokemon.genderRatio.male == "100")
                    ? PokemonGender.maleOnly
                    : PokemonGender.undefinied,
        ball = PokeballType.undefined,
        captured = false,
        catchDate = "",
        originalLocation = gameSelected.name,
        currentLocation = gameSelected.name,
        level = kValueNotFound,
        ability = kValueNotFound,
        game = gameSelected,
        trainerName = '',
        capturedMethod = CaptureMethod.unknown,
        attributes = [];

  /// The same Pokémon as an entry of its own, without its forms.
  Item.copy(Item item)
      : id = newId(),
        ref = item.ref,
        slug = item.slug,
        name = item.name,
        formName = item.formName,
        number = item.number,
        natDexNumber = item.natDexNumber,
        label = item.label,
        nickname = item.nickname,
        genderSlot = item.genderSlot,
        sourceList = item.sourceList,
        type1 = item.type1,
        type2 = item.type2,
        forms = [],
        gender = item.gender,
        ball = item.ball,
        captured = item.captured,
        catchDate = item.catchDate,
        currentLocation = item.currentLocation,
        originalLocation = item.originalLocation,
        level = item.level,
        ability = item.ability,
        game = item.game,
        trainerName = item.trainerName,
        capturedMethod = item.capturedMethod,
        attributes = [...item.attributes],
        _unknown = item._unknown;

  static String newId() => const Uuid().v4();

  String get displayName => nickname.isEmpty ? label : nickname;

  // ---------------------------------------------------------------- saving

  /// One entry of a tracker is identified by its form and gender slot.
  String get slot => '$slug|${_slotCode(genderSlot)}';

  static String _slotCode(SpriteGender slot) =>
      slot == SpriteGender.both ? 'any' : slot.name;

  static String _cut(String text, int max) {
    final trimmed = text.trim();
    // By character, so an emoji is never cut in half.
    return trimmed.length <= max
        ? trimmed
        : trimmed.characters.takeWhile((() {
            var length = 0;
            return (String c) => (length += c.length) <= max;
          })()).toString().trim();
  }

  /// For saving. [position] and the number are only kept in custom trackers.
  Entry toEntry({int? position}) {
    final catalog = Catalog.current;
    final date = DateTime.tryParse(catchDate);
    final known = compactEntry({
      'id': id,
      'form': slug,
      'gender_slot': _slotCode(genderSlot),
      'captured': captured,
      'nickname': _cut(nickname, 40),
      'gender': switch (gender) {
        PokemonGender.male || PokemonGender.maleOnly => 'male',
        PokemonGender.female || PokemonGender.femaleOnly => 'female',
        PokemonGender.genderless => 'genderless',
        PokemonGender.undefinied => 'unknown',
      },
      'is_shiny': attributes.contains(PokemonAttributes.isShiny),
      'is_alpha': attributes.contains(PokemonAttributes.isAlpha),
      'has_costume': attributes.contains(PokemonAttributes.hasCostume),
      'ball': catalog.ballSlug(ball),
      'ability': catalog.abilitySlug(ability),
      'level': int.tryParse(level)?.clamp(1, 100),
      'caught_on': date == null
          ? null
          : '${date.year}-${'${date.month}'.padLeft(2, '0')}-'
              '${'${date.day}'.padLeft(2, '0')}',
      'capture_method': capturedMethod.name,
      'trainer_name': _cut(trainerName, 40),
      'original_game': catalog.game(originalLocation)?.slug,
      'current_game': catalog.game(currentLocation)?.slug,
      'source_list_id': sourceList,
      if (position != null) ...{
        'position': position,
        'custom_number': _cut(number, 20),
      }
    });
    return {..._unknown, ...known};
  }

  /// Fills in what was saved.
  void apply(Entry entry) {
    final catalog = Catalog.current;
    String game(String field) =>
        catalog.gameBySlug(entry[field])?.name ?? 'Unknown';
    id = entry['id'];
    genderSlot = switch (entry['gender_slot']) {
      'male' => SpriteGender.male,
      'female' => SpriteGender.female,
      _ => SpriteGender.both,
    };
    captured = entry['captured'] ?? false;
    nickname = entry['nickname'] ?? '';
    // A form with only one option keeps it.
    if (const [PokemonGender.male, PokemonGender.female, PokemonGender.undefinied]
        .contains(gender)) {
      gender = switch (entry['gender']) {
        'male' => PokemonGender.male,
        'female' => PokemonGender.female,
        _ => PokemonGender.undefinied,
      };
    }
    attributes = [
      if (entry['is_shiny'] == true) PokemonAttributes.isShiny,
      if (entry['is_alpha'] == true) PokemonAttributes.isAlpha,
      if (entry['has_costume'] == true) PokemonAttributes.hasCostume,
    ];
    ball = catalog.ballBySlug(entry['ball']) ?? PokeballType.undefined;
    ability = catalog.abilities[entry['ability']] ?? kValueNotFound;
    level = '${entry['level'] ?? kValueNotFound}';
    catchDate = entry['caught_on'] ?? '';
    capturedMethod =
        CaptureMethod.values.byName(entry['capture_method'] ?? 'unknown');
    trainerName = entry['trainer_name'] ?? '';
    originalLocation = game('original_game');
    currentLocation = game('current_game');
    sourceList = entry['source_list_id'];
    number = entry['custom_number'] ?? number;
    _unknown = {
      if (entry['ball'] != null && ball == PokeballType.undefined)
        'ball': entry['ball'],
      if (entry['ability'] != null && ability == kValueNotFound)
        'ability': entry['ability'],
      for (final field in ['original_game', 'current_game'])
        if (entry[field] != null && game(field) == 'Unknown')
          field: entry[field],
    };
  }

  /// Marks the current state as the empty slot of a tracker, which isn't
  /// saved.
  void markUntouched() => _untouched = toEntry();

  bool get isTouched =>
      _untouched == null || !sameEntry({...toEntry(), 'id': null}, {..._untouched!, 'id': null});

  formattedTypes() {
    var union = type1.name;
    if (type2 != null) {
      String? uni = type2?.name;
      union = '$union/$uni';
    }
    return union;
  }

  /// This Pokémon in the catalog.
  Pokemon? get dexForm => Catalog.current.form(slug);

  bool get isShiny => attributes.contains(PokemonAttributes.isShiny);

  /// Always the picture for the current shiny and gender choices.
  String get imageUrl =>
      dexForm?.spriteUrl(
          shiny: isShiny,
          gender: switch (gender) {
            PokemonGender.female => SpriteGender.female,
            PokemonGender.male => SpriteGender.male,
            _ => SpriteGender.both,
          }) ??
      Catalog.current.notAvailable;

  bool hasGenderDiff() => dexForm?.hasGenderSprites ?? false;

  /// Looks at every Pokémon below a group, however deep.
  static CaptureType isCaptured(Item pokemon) {
    final slots = [pokemon].asFlatList();
    if (slots.every((item) => item.captured)) return CaptureType.full;
    return slots.any((item) => item.captured)
        ? CaptureType.partial
        : CaptureType.empty;
  }
}

extension ListItemExtensions on List<Item>? {
  List<Item> asFlatList() {
    List<Item> filtered = [];

    for (var pokemon in this!) {
      if (pokemon.forms.isEmpty) {
        filtered.add(pokemon);
      } else {
        List<Item> pokemons = pokemon.forms.asFlatList();
        if (pokemons.isNotEmpty) {
          filtered.addAll(pokemons);
        }
      }
    }

    return filtered;
  }
}

extension Filter on List<Item>? {
  Item current(List<int> indexes) {
    Item pokemon = this![indexes.first];
    for (var i = 1; i < indexes.length; i++) {
      pokemon = pokemon.forms[indexes[i]];
    }
    return pokemon;
  }

  bool isFirst(List<int> indexes) {
    Item currentPokemon = current(indexes);
    Item firstPokemon = this!.first;
    while (firstPokemon.forms.isNotEmpty) {
      firstPokemon = firstPokemon.forms.first;
    }
    if (firstPokemon == currentPokemon) return true;
    return false;
  }

  bool isLast(List<int> indexes) {
    Item currentPokemon = current(indexes);
    Item lastPokemon = this!.last;
    while (lastPokemon.forms.isNotEmpty) {
      lastPokemon = lastPokemon.forms.last;
    }
    if (lastPokemon == currentPokemon) return true;
    return false;
  }

  List<Item> applyAllFilters(
    List<FilterType> filters,
    String? words,
  ) {
    List<Item> temp = [...this!];

    for (var filter in filters) {
      switch (filter) {
        case FilterType.byValue:
          // temp = temp.findByName(words!);
          temp = temp.findByName(words!);
          break;
        case FilterType.numAsc:
          temp.sort((a, b) => a.number.compareTo(b.number));
          break;
        case FilterType.numDesc:
          temp.sort((a, b) => b.number.compareTo(a.number));
          break;
        case FilterType.nameAsc:
          temp.sort((a, b) => a.name.compareTo(b.name));
          break;
        case FilterType.nameDesc:
          temp.sort((a, b) => b.name.compareTo(a.name));
          break;
        default:
          return this!;
      }
    }

    return temp;
  }

  findByType(List<String>? types) {
    List<Item> filtered = [];

    for (var pokemon in this!) {
      if (pokemon.forms.isEmpty) {
        if (matchesTypes(types!, pokemon)) {
          filtered.add(pokemon);
        }
      } else {
        List<Item> pokemons = pokemon.forms.findByType(types);
        if (pokemons.isNotEmpty) {
          filtered.addAll(pokemons);
        }
      }
    }

    return filtered;
  }

  findByName(String value) {
    if (int.tryParse(value) != null) return findByNumber(int.parse(value));
    List<Item> filtered = [];

    for (var pokemon in this!) {
      if (pokemon.forms.isEmpty) {
        if (pokemon.name.toLowerCase().startsWith(value.toLowerCase())) {
          filtered.add(pokemon);
        }
      } else {
        List<Item> pokemons = pokemon.forms.findByName(value);
        if (pokemons.isNotEmpty) {
          filtered.addAll(pokemons);
        }
      }
    }

    return filtered;
  }

  findByNumber(int value) {
    List<Item> filtered = [];

    if (this!.any((element) => element.number == "")) {
      return List<Item>.empty(growable: true);
    }

    for (var pokemon in this!) {
      if (pokemon.forms.isEmpty) {
        if (int.parse(pokemon.number) == value) {
          filtered.add(pokemon);
        }
      } else {
        List<Item> pokemons = pokemon.forms.findByNumber(value);
        if (pokemons.isNotEmpty) {
          filtered.addAll(pokemons);
        }
      }
    }

    return filtered;
  }
}

/// Pokédex-style type match: every listed type must be present, and the
/// same type listed twice means "only that type" (mono-type).
bool matchesTypes(List<String> wanted, Item pokemon) {
  final owned = [pokemon.type1.name, if (pokemon.type2 != null) pokemon.type2!.name];
  if (wanted.length == 2 && wanted[0] == wanted[1]) {
    return owned.length == 1 && owned[0] == wanted[0];
  }
  return wanted.every(owned.contains);
}

containsType(List<String> filterTypes, List<PokemonType?> pkmTypes) {
  if (!filterTypes.contains(pkmTypes[0]!.name)) return false;
  if (filterTypes.length == 2 && pkmTypes[1] == null) return false;
  if (filterTypes.length == 1 && pkmTypes[1] != null) return false;
  if (filterTypes.length == 2 && pkmTypes[1] != null) {
    if (!filterTypes.contains(pkmTypes[1]!.name)) return false;
  }
  return true;
}
