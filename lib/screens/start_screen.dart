import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/disclaimer.dart';
import 'package:oaks_legacy/components/main_button.dart';
import 'package:oaks_legacy/components/pkm_contact.dart';
import 'package:oaks_legacy/components/pkm_donate.dart';
import 'package:oaks_legacy/components/pkm_login.dart';
import 'package:oaks_legacy/components/pkm_news.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/item/item_list_screen.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/pokedex/pokedex_list_screen.dart';
import 'package:oaks_legacy/screens/your_trackers.dart';
import 'preferences_screen.dart';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: kDexNavy,
      body: Stack(
        children: [
          const Positioned(
            left: -48,
            top: -36,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.07,
                child: Image(
                  image: AssetImage('images/background/ball_piece_4.png'),
                  width: 260,
                  height: 260,
                ),
              ),
            ),
          ),
          Column(
            children: [
              SizedBox(height: top + 52),
              const Expanded(child: _HomeMenu()),
              const Disclaimer(),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: PkmAccountIcon(
                  overlay: false,
                  callBack: () => setState(() {}),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (kFlags.displayNews) const PkmNewsIcon(),
                    if (loggedUserId != '' && kFlags.displayContactUs)
                      const PkmContactIcon(),
                    if (kFlags.displayDonate) const PkmDonateIcon(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeMenu extends StatelessWidget {
  const _HomeMenu();

  @override
  Widget build(BuildContext context) {
    final destinations = <MainScreenButton>[
      MainScreenButton(
        title: 'Pokédex',
        subtitle: 'Check data of all Pokemon!',
        image: 'main/mew.png',
        screen: PokedexListScreen(pokemons: kPokedex),
      ),
      const MainScreenButton(
        title: 'Collection',
        subtitle: 'See and edit your collection.',
        image: 'main/pikachu.png',
        screen: CollectionScreen(),
      ),
      const MainScreenButton(
        title: 'Trackers',
        subtitle: 'Track your progress through game pokedex!',
        image: 'main/eevee.png',
        screen: YourTrackersScreen(),
      ),
      const MainScreenButton(
        title: 'Looking For',
        subtitle: 'Make a list of the pokemon you are looking for.',
        image: 'main/bulbasaur.png',
        screen: LookingForScreen(),
      ),
      const MainScreenButton(
        title: 'For Trade',
        subtitle: 'Show everyone what you have for trade!',
        image: 'main/charmander.png',
        screen: ForTradeScreen(),
      ),
      const MainScreenButton(
        title: 'Settings',
        subtitle: 'Set up trainer names and other configs',
        image: 'main/squirtle.png',
        screen: PreferencesScreen(),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1040 ? 3 : (width >= 560 ? 2 : 1);
        final wide = width >= 720;
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final cardHeight = (112 * scale).clamp(112.0, 168.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 980),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        "Oak's Legacy",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'SigmarOne',
                          color: kDexCream,
                          fontSize: wide ? 48 : 34,
                          height: 1.05,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: destinations.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        mainAxisExtent: cardHeight,
                      ),
                      itemBuilder: (context, index) => destinations[index],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
