import 'package:flutter_test/flutter_test.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/pokemon.dart';
import 'package:oaks_legacy/utils/items_manager.dart';

import 'test_utils.dart';

void main() {
  setUpAll(useTestCatalog);

  final game = Game(
      name: 'Pokemon Sword',
      dex: 'New Dex',
      number: '999',
      notes: '',
      shinyLocked: 'UNLOCKED');

  for (final (number, gender) in [
    ('0001', PokemonGender.undefinied),
    ('0128', PokemonGender.maleOnly),
    ('0144', PokemonGender.genderless),
    ('0113', PokemonGender.femaleOnly),
  ]) {
    test('new item from the Pokédex: $number', () {
      final pokemon = species(number);
      final item = Item.fromDex(pokemon, game);
      expect([item.name, item.number, item.natDexNumber],
          [pokemon.name, number, number]);
      expect(item.gender, gender);
      expect(item.captured, isFalse);
      expect(item.originalLocation, 'Pokemon Sword');
      expect(item.forms.length, pokemon.forms.length);
      expect(item.dexForm?.ref, pokemon.ref);
      expect(Item.fromDex(pokemon, game, useGameDexNumber: true).number,
          '999');
    });
  }

  test('everything about a Pokémon survives saving', () {
    final item = Item.fromDex(species('0025'), game)
      ..captured = true
      ..nickname = 'Sparky'
      ..gender = PokemonGender.female
      ..attributes = [...PokemonAttributes.values]
      ..ball = PokeballType.greatBall
      ..ability = species('0025').hiddenAbility
      ..level = '42'
      ..catchDate = '2026-02-03 21:15:00'
      ..capturedMethod = CaptureMethod.raid
      ..trainerName = 'Ash'
      ..originalLocation = 'Pokemon Scarlet'
      ..currentLocation = 'Pokemon HOME';
    final entry = item.toEntry();
    expect(entry, {
      'id': item.id,
      'form': 'pikachu',
      'captured': true,
      'nickname': 'Sparky',
      'gender': 'female',
      'is_shiny': true,
      'is_alpha': true,
      'has_costume': true,
      'ball': 'great-ball',
      'ability': 'lightning-rod',
      'level': 42,
      'caught_on': '2026-02-03',
      'capture_method': 'raid',
      'trainer_name': 'Ash',
      'original_game': 'scarlet',
      'current_game': 'home',
    });
    final again = itemFromEntry(entry)!;
    expect(again.toEntry(), entry);
    expect([again.displayName, again.label], ['Sparky', 'Pikachu']);
  });

  test('every ball, ability and game has a code both ways', () {
    final catalog = Catalog.current;
    for (final ball in PokeballType.values.skip(1)) {
      expect(catalog.ballBySlug(catalog.ballSlug(ball)), ball);
    }
    for (final game in catalog.games) {
      expect(catalog.gameBySlug(catalog.game(game.name)!.slug), game);
    }
    for (final MapEntry(:key, :value) in catalog.abilities.entries) {
      expect(catalog.abilitySlug(value), key);
    }
  });

  test('every form can be saved and opened', () {
    void check(Pokemon pokemon) {
      final item = Item.fromDex(pokemon.withForms(const []), Game.none());
      final again = itemFromEntry(item.toEntry());
      expect(again?.toEntry(), item.toEntry(), reason: pokemon.ref);
      expect(again?.imageUrl, item.imageUrl);
      pokemon.forms.where((form) => form.ref != pokemon.ref).forEach(check);
    }

    kPokedex.forEach(check);
  });

  test('values this version does not know are kept', () {
    final entry = {
      'id': 'a',
      'form': 'pikachu',
      'ball': 'ball-of-the-future',
      'ability': 'new-ability',
      'current_game': 'next-game',
    };
    final item = itemFromEntry(entry)!;
    expect(item.toEntry(), entry);
    item.ball = PokeballType.ultraBall;
    expect(item.toEntry()['ball'], 'ultra-ball');
    expect(itemFromEntry({'id': 'b', 'form': 'not-yet-known'}), isNull);
  });

  test('values the server would refuse are cleaned up', () {
    final item = Item.fromDex(species('0025'), game)
      ..level = '999'
      ..nickname = '  ${'x' * 60}'
      ..trainerName = '${'x' * 39}😀';
    expect(item.toEntry()['level'], 100);
    expect(item.toEntry()['nickname'], 'x' * 40);
    expect(item.toEntry()['trainer_name'], 'x' * 39);
    item.level = kValueNotFound;
    expect(item.toEntry().containsKey('level'), isFalse);
  });

  test('the picture follows shiny and gender', () {
    final starly = species('0396');
    final item = Item.fromDex(starly, game)..gender = PokemonGender.male;
    expect(item.hasGenderDiff(), isTrue);
    expect(item.imageUrl, starly.spriteUrl(gender: SpriteGender.male));
    item.attributes = [PokemonAttributes.isShiny];
    item.gender = PokemonGender.female;
    expect(item.imageUrl,
        starly.spriteUrl(shiny: true, gender: SpriteGender.female));
  });
}
