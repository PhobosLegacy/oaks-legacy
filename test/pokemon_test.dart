import 'package:flutter_test/flutter_test.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/game.dart';
import 'package:oaks_legacy/models/pokemon.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';

import 'test_utils.dart';

void main() {
  setUpAll(useTestCatalog);

  List<String> refs(Pokemon pokemon) =>
      pokemon.forms.map((form) => form.ref).toList();

  test('one entry per species, in order', () {
    expect(Catalog.current.pokedex.length, 1028);
    expect(species('0001').name, 'Bulbasaur');
    expect(species('0001').forms, isEmpty);
  });

  test('details are read from the catalog', () {
    final p = species('0003');
    expect([p.name, p.species, p.height, p.weight, p.generation],
        ['Venusaur', 'Seed Pokémon', '2.0m', '100.0kg', '1']);
    expect([p.type1, p.type2], [PokemonType.grass, PokemonType.poison]);
    expect([p.abilities, p.hiddenAbility], [
      ['Overgrow'],
      'Chlorophyll'
    ]);
    expect(p.weakness.quarter, ['grass']);
    expect([p.genderRatio.male, p.genderRatio.female], ['87.5', '12.5']);
    expect([p.breeding.cycles, p.breeding.getSteps()],
        ['20', '(4,884-5,140 steps)']);
  });

  test('forms: the base is listed first, nested forms keep their place', () {
    expect(refs(species('0003')),
        ['venusaur', 'mega-venusaur', 'gigantamax-venusaur']);
    final tauros = species('0128');
    expect(refs(tauros), ['tauros', 'paldean-tauros-combat-breed']);
    expect(refs(tauros.forms[1]), [
      'paldean-tauros-combat-breed',
      'paldean-tauros-blaze-breed',
      'paldean-tauros-aqua-breed'
    ]);
  });

  test('species without a base form get an entry that groups them', () {
    final urshifu = species('0892');
    expect([urshifu.isGroup, urshifu.formName], [true, '']);
    expect(refs(urshifu),
        ['urshifu-single-strike-style', 'urshifu-rapid-strike-style']);
    final alcremie = species('0869');
    expect(alcremie.isGroup, isTrue);
    expect(alcremie.forms.first.forms.length, 9);
  });

  test('sprites follow shiny and gender, never the file name', () {
    final p = species('0003');
    expect(p.hasGenderSprites, isTrue);
    expect(
        {
          for (final shiny in [true, false])
            for (final gender in [SpriteGender.male, SpriteGender.female])
              p.spriteUrl(shiny: shiny, gender: gender)
        }.length,
        4);
    expect(p.spriteUrl(), p.spriteUrl(gender: SpriteGender.male));
  });

  test('a missing sprite shows the "Not available" image', () {
    final missing = Catalog.current.notAvailable;
    expect(species('1026').spriteUrl(), missing);
    final eternal = species('0670')
        .forms
        .firstWhere((form) => form.ref == 'floette-eternal-flower');
    expect(eternal.spriteUrl(), isNot(missing));
    expect(eternal.spriteUrl(shiny: true), missing);
  });

  test('every ball, type and game has its own image', () {
    final catalog = Catalog.current;
    final balls = PokeballType.values.map(catalog.ballImage).toSet();
    expect(balls.length, PokeballType.values.length);
    expect(PokemonType.values.map(catalog.typeImage).toSet().length, 18);
    for (final method in CaptureMethod.values) {
      expect(catalog.image('methods/${method.name}'),
          isNot(catalog.notAvailable));
    }
    expect(catalog.gameImage('Pokemon Home'), catalog.gameImage('Pokemon HOME'));
  });

  test('exclusive notes use the colour of the game they name', () {
    Game entry(String game, String notes) =>
        Game(name: game, dex: '', number: '', notes: notes, shinyLocked: '');
    final pearl = Game.gameColor('Pokemon Shining Pearl');
    // The short note is how trackers saved by the current website say it.
    for (final note in ['Pearl Exclusive', 'Shining Pearl Exclusive']) {
      expect(Game.noteColor(entry('Pokemon Brilliant Diamond', note)), pearl);
    }
    expect(Game.noteColor(entry('Pokemon Go', '')), isNull);
  });

  test('every evolution links two forms the Pokédex shows', () async {
    await DexData.ensure(Catalog.current.pokedex);
    final pairs = {
      for (final e in Catalog.current.evolutions) (e.from, e.to)
    };
    expect(DexData.edges.length, pairs.length);
  });
}
