import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/pokedex/evolution_line.dart';

import 'test_utils.dart';

void main() {
  setUpAll(() async {
    useTestCatalog();
    await DexData.ensure(kPokedex);
  });

  DexForm form(String slug) => DexData.species
      .expand((s) => s.forms)
      .firstWhere((f) => f.pokemon.ref == slug);

  Future<void> show(WidgetTester tester, String slug) =>
      tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EvolutionLine(
                active: form(slug),
                shiny: false,
                gender: SpriteGender.both,
                onOpen: (_) {}),
          ),
        ),
      ));

  testWidgets('each Lycanroc has its own method', (tester) async {
    for (final slug in ['rockruff', 'lycanroc-dusk-form']) {
      await show(tester, slug);
      expect(find.text('Rockruff'), findsOneWidget);
      expect(find.text('Level 25 during the day'), findsOneWidget);
      expect(find.text('Level 25 at night'), findsOneWidget);
      expect(find.text('Level 25 at dusk, with the Own Tempo Ability'),
          findsOneWidget);
    }
  });

  testWidgets('ways from other games are listed too', (tester) async {
    await show(tester, 'onix');
    expect(find.textContaining('(Legends: Arceus)'), findsOneWidget);
    expect(find.text('Mega'), findsOneWidget);
  });

  testWidgets('the line follows the chosen variant', (tester) async {
    await show(tester, 'burmy-sandy-cloak');
    expect(find.textContaining('Sandy Cloak'), findsNWidgets(2));
    expect(find.text('Mothim'), findsOneWidget);
    expect(find.textContaining('Trash Cloak'), findsNothing);
  });

  testWidgets('only one of the 63 Alcremie is shown, the open one if any',
      (tester) async {
    await show(tester, 'milcery');
    expect(find.textContaining('Alcremie'), findsOneWidget);
    await show(tester, 'alcremie-berry-sweet-ruby-cream');
    expect(find.text('Alcremie (Berry Sweet: Ruby Cream)'), findsOneWidget);
    expect(find.text('Milcery'), findsOneWidget);
  });

  testWidgets('regional lines are kept apart', (tester) async {
    await show(tester, 'alolan-meowth');
    for (final name in ['Meowth', 'Persian', 'Alolan Persian', 'Perrserker']) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
  });

  testWidgets('every form can be drawn, with its neighbours', (tester) async {
    for (final entry in DexData.species) {
      for (final f in entry.forms) {
        expect(() => EvolutionLine.hasLine(f), returnsNormally,
            reason: f.label);
      }
    }
    final evolving = DexData.edges.expand((e) => [e.from, e.to]).toSet();
    expect(evolving.where((f) => !EvolutionLine.hasLine(f)), isEmpty);
  });
}
