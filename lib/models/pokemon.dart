import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'breeding.dart';
import 'gender_ratio.dart';
import 'sprite.dart';
import 'weakness.dart';
import 'game.dart';
import 'enums.dart';

class Pokemon {
  Pokemon({
    required this.ref,
    required this.slug,
    required this.number,
    required this.generation,
    required this.name,
    required this.formName,
    required this.species,
    required this.height,
    required this.weight,
    required this.type1,
    this.type2,
    required this.sprites,
    required this.games,
    required this.weakness,
    required this.abilities,
    required this.hiddenAbility,
    required this.breeding,
    required this.genderRatio,
    this.isGroup = false,
    this.forms = const [],
  });

  /// Identifies this entry: [slug], or the species' slug for a group.
  final String ref;

  /// The form's slug in the catalog, such as "mega-venusaur". A group stands
  /// for its default form.
  final String slug;

  /// National dex number, e.g. "0003".
  final String number;
  final String generation;
  final String name;
  final String formName;
  final String species;
  final String height;
  final String weight;
  final PokemonType type1;
  final PokemonType? type2;
  final List<Sprite> sprites;
  final List<Game> games;
  final Weakness weakness;
  final List<String> abilities;
  final String hiddenAbility;
  final Breeding breeding;
  final GenderRatio genderRatio;

  /// True for a species entry that only groups its forms (Alcremie, Urshifu).
  final bool isGroup;

  /// Empty, or the variants in order. Unless [isGroup], the first is this
  /// Pokémon itself.
  final List<Pokemon> forms;

  Pokemon withForms(List<Pokemon> forms) => Pokemon(
        ref: ref,
        slug: slug,
        number: number,
        generation: generation,
        name: name,
        formName: formName,
        species: species,
        height: height,
        weight: weight,
        type1: type1,
        type2: type2,
        sprites: sprites,
        games: games,
        weakness: weakness,
        abilities: abilities,
        hiddenAbility: hiddenAbility,
        breeding: breeding,
        genderRatio: genderRatio,
        isGroup: isGroup,
        forms: forms,
      );

  /// Male and female look different.
  bool get hasGenderSprites =>
      sprites.any((s) => s.gender == SpriteGender.male) &&
      sprites.any((s) => s.gender == SpriteGender.female);

  /// The picture for these options. Null when there is none, for example a
  /// shiny that was never released.
  Sprite? sprite(
      {bool shiny = false, SpriteGender gender = SpriteGender.both}) {
    final options = sprites.where((s) => s.shiny == shiny);
    return options.firstWhereOrNull((s) => s.gender == gender) ??
        options.firstWhereOrNull((s) => s.gender == SpriteGender.both) ??
        options.firstWhereOrNull((s) => s.gender == SpriteGender.male) ??
        options.firstOrNull;
  }

  String spriteUrl(
      {bool shiny = false, SpriteGender gender = SpriteGender.both}) {
    final match = sprite(shiny: shiny, gender: gender);
    return match == null
        ? Catalog.current.notAvailable
        : Catalog.current.url(match.path);
  }

  formattedTypes() {
    var union = type1.name;
    if (type2 != null) {
      String? uni = type2?.name;
      union = '$union/$uni';
    }
    return union;
  }

  static Image typeImage(PokemonType type, {double? size}) =>
      Image.network(Catalog.current.typeImage(type), width: size ?? 23);

  static Color typeColor(PokemonType type, bool isSecondaryColor) {
    switch (type) {
      case PokemonType.bug:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(132, 196, 4, 1)
            : const Color.fromRGBO(177, 218, 94, 1);
      case PokemonType.dark:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(92, 84, 100, 1)
            : const Color.fromRGBO(148, 142, 155, 1);
      case PokemonType.dragon:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(4, 115, 204, 1)
            : const Color.fromRGBO(87, 161, 221, 1);
      case PokemonType.electric:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(252, 212, 4, 1)
            : const Color.fromRGBO(252, 227, 89, 1);
      case PokemonType.fire:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(252, 156, 60, 1)
            : const Color.fromRGBO(252, 188, 133, 1);
      case PokemonType.grass:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(52, 196, 76, 1)
            : const Color.fromRGBO(127, 215, 139, 1);
      case PokemonType.fairy:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(252, 159, 237, 1)
            : const Color.fromRGBO(252, 184, 244, 1);
      case PokemonType.fighting:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(228, 44, 108, 1)
            : const Color.fromRGBO(236, 116, 154, 1);
      case PokemonType.flying:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(140, 172, 228, 1)
            : const Color.fromRGBO(178, 200, 236, 1);
      case PokemonType.ghost:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(76, 108, 180, 1)
            : const Color.fromRGBO(137, 157, 205, 1);
      case PokemonType.ground:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(236, 116, 52, 1)
            : const Color.fromRGBO(236, 148, 100, 1);
      case PokemonType.ice:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(76, 212, 196, 1)
            : const Color.fromRGBO(147, 228, 220, 1);
      case PokemonType.normal:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(148, 156, 164, 1)
            : const Color.fromRGBO(182, 189, 194, 1);
      case PokemonType.poison:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(180, 100, 204, 1)
            : const Color.fromRGBO(206, 154, 223, 1);
      case PokemonType.psychic:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(252, 100, 116, 1)
            : const Color.fromRGBO(252, 150, 161, 1);
      case PokemonType.rock:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(204, 180, 132, 1)
            : const Color.fromRGBO(219, 206, 173, 1);
      case PokemonType.steel:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(92, 140, 164, 1)
            : const Color.fromRGBO(154, 186, 198, 1);
      case PokemonType.water:
        return (!isSecondaryColor)
            ? const Color.fromRGBO(52, 148, 220, 1)
            : const Color.fromRGBO(144, 196, 236, 1);
    }
  }

  Game getGameDex(String gameName, String dexName) {
    return games.firstWhere(
        (element) => element.name == gameName && element.dex == dexName);
  }

  bool hasGameAndDex(String gameName, String gameDex) {
    return games.any((game) => game.name == gameName && game.dex == gameDex);
  }
}

extension Filter on List<Pokemon>? {
  findByName(String value) {
    if (int.tryParse(value) != null) return findByNumber(int.parse(value));
    List<Pokemon> filtered = [];

    for (var pokemon in this!) {
      if (pokemon.forms.isEmpty) {
        if (pokemon.name.toLowerCase().startsWith(value.toLowerCase())) {
          filtered.add(pokemon);
        }
      } else {
        List<Pokemon> pokemons = pokemon.forms.findByName(value);
        if (pokemons.isNotEmpty) {
          filtered.addAll(pokemons);
        }
      }
    }

    return filtered;
  }

  findByNumber(int value) {
    List<Pokemon> filtered = [];

    for (var pokemon in this!) {
      if (pokemon.forms.isEmpty) {
        if (int.parse(pokemon.number) == value) {
          filtered.add(pokemon);
        }
      } else {
        List<Pokemon> pokemons = pokemon.forms.findByNumber(value);
        if (pokemons.isNotEmpty) {
          filtered.addAll(pokemons);
        }
      }
    }

    return filtered;
  }

  findByType(List<String>? types) {
    List<Pokemon> filtered = [];

    for (var pokemon in this!) {
      if (pokemon.forms.isEmpty) {
        if (containsType(types!, [pokemon.type1, pokemon.type2])) {
          filtered.add(pokemon);
        }
      } else {
        List<Pokemon> pokemons = pokemon.forms.findByType(types);
        if (pokemons.isNotEmpty) {
          filtered.addAll(pokemons);
        }
      }
    }

    return filtered;
  }

  findByGeneration(List<String> generations) {
    List<Pokemon> filtered = [];

    for (var pokemon in this!) {
      if (pokemon.forms.isEmpty) {
        if (generations.contains(pokemon.generation)) {
          filtered.add(pokemon);
        }
      } else {
        List<Pokemon> pokemons = pokemon.forms.findByGeneration(generations);
        if (pokemons.isNotEmpty) {
          filtered.addAll(pokemons);
        }
      }
    }

    return filtered;
  }

  applyAllFilters(List<FilterType> filters, String? words, List<String>? types,
      List<String>? generations) {
    List<Pokemon> temp = [];
    temp.addAll(kPokedex);

    for (var filter in filters) {
      switch (filter) {
        case FilterType.byValue:
          temp = temp.findByName(words!);
          break;
        case FilterType.byType:
          if (types != null && types.isNotEmpty) {
            temp = temp.findByType(types);
          }
          break;
        case FilterType.generation:
          if (generations != null && generations.isNotEmpty) {
            temp = temp.findByGeneration(generations);
          }
          break;
        case FilterType.numAsc:
          temp.sort(
              (a, b) => int.parse(a.number).compareTo(int.parse(b.number)));
          break;
        case FilterType.numDesc:
          temp.sort(
              (a, b) => int.parse(b.number).compareTo(int.parse(a.number)));
          break;
        case FilterType.nameAsc:
          temp.sort((a, b) => a.name.compareTo(b.name));
          break;
        case FilterType.nameDesc:
          temp.sort((a, b) => b.name.compareTo(a.name));
          break;
        default:
          return this;
      }
    }

    return temp;
  }

  checkParent(indexes) {
    Pokemon parent = current(indexes.take(indexes.length - 1).toList());

    if ((indexes.last + 1) == parent.forms.length) {
      indexes.removeLast();
      if (indexes.length == 1) return indexes;
      checkParent(indexes);
    }

    return indexes;
  }

  List<int> nextIndex(List<int> indexes) {
    if (indexes.length == 1) {
      indexes.last++;
    } else {
      indexes = checkParent(indexes);
      indexes.last++;
    }

    Pokemon nextPokemon = current(indexes);
    while (nextPokemon.forms.isNotEmpty) {
      indexes.add(0);
      nextPokemon = current(indexes);
    }
    return indexes;
  }

  removeLastIndex(indexes) {
    if ((indexes.last) == 0) {
      indexes.removeLast();
      removeLastIndex(indexes);
    }
    return indexes;
  }

  List<int> previousIndex(List<int> indexes) {
    if (indexes.length == 1) {
      indexes.last--;
    } else {
      indexes = removeLastIndex(indexes);
      indexes.last--;
    }

    Pokemon nextPokemon = current(indexes);
    while (nextPokemon.forms.isNotEmpty) {
      indexes.add(nextPokemon.forms.length - 1);
      nextPokemon = current(indexes);
    }
    return indexes;
  }

  Pokemon current(List<int> indexes) {
    Pokemon pokemon = this![indexes.first];
    for (var i = 1; i < indexes.length; i++) {
      pokemon = pokemon.forms[indexes[i]];
    }
    return pokemon;
  }

  bool isFirst(List<int> indexes) {
    Pokemon currentPokemon = current(indexes);
    Pokemon firstPokemon = this!.first;
    while (firstPokemon.forms.isNotEmpty) {
      firstPokemon = firstPokemon.forms.first;
    }
    if (firstPokemon == currentPokemon) return true;
    return false;
  }

  bool isLast(List<int> indexes) {
    Pokemon currentPokemon = current(indexes);
    Pokemon lastPokemon = this!.last;
    while (lastPokemon.forms.isNotEmpty) {
      lastPokemon = lastPokemon.forms.last;
    }
    if (lastPokemon == currentPokemon) return true;
    return false;
  }

  List<Pokemon> asFlatList() {
    List<Pokemon> filtered = [];

    for (var pokemon in this!) {
      if (pokemon.forms.isEmpty) {
        filtered.add(pokemon);
      } else {
        List<Pokemon> pokemons = pokemon.forms.asFlatList();
        if (pokemons.isNotEmpty) {
          filtered.addAll(pokemons);
        }
      }
    }

    return filtered;
  }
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
