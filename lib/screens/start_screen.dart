import 'package:flutter/material.dart';
import 'package:oaks_legacy/components/disclaimer.dart';
import 'package:oaks_legacy/components/main_button.dart';
import 'package:oaks_legacy/components/pkm_contact.dart';
import 'package:oaks_legacy/components/pkm_donate.dart';
import 'package:oaks_legacy/components/pkm_login.dart';
import 'package:oaks_legacy/components/pkm_news.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/app_startup.dart';
import 'package:oaks_legacy/item/item_list_screen.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/pokedex/pokedex_list_screen.dart';
import 'package:oaks_legacy/screens/your_trackers.dart';
import 'package:oaks_legacy/screens/forgotpassword_screen.dart';
import 'package:oaks_legacy/screens/maintainance_screen.dart';
import 'preferences_screen.dart';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  /// Started once per app session; later visits to this screen (e.g. after
  /// a password reset) reuse the finished load and show the menu at once.
  static Future<AppStart>? _boot;

  late Future<AppStart> _ready = _boot ??= startApp();
  static bool _openedReset = false;

  void _retry() {
    setState(() {
      _boot = null;
      _ready = _boot ??= startApp();
    });
  }

  /// A password-reset link opens its screen on top once loading is done.
  void _openReset(String code) {
    if (_openedReset) return;
    _openedReset = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ForgotPasswordScreen(resetCode: code),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppStart>(
      future: _ready,
      builder: (context, snapshot) {
        final start = snapshot.data;
        if (start != null && start.maintenance) {
          return const MaintainanceScreen();
        }
        if (start?.resetCode != null) _openReset(start!.resetCode!);
        return _scaffold(
          ready: start != null,
          failed: snapshot.hasError,
        );
      },
    );
  }

  Widget _scaffold({required bool ready, required bool failed}) {
    final top = MediaQuery.paddingOf(context).top;
    const fade = Duration(milliseconds: 280);
    return Scaffold(
      backgroundColor: kDexNavy,
      body: Stack(
        children: [
          // Same spot and size as the web splash in web/index.html.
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
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: fade,
              switchInCurve: Curves.easeOut,
              child: ready
                  ? Column(
                      key: const ValueKey('home'),
                      children: [
                        SizedBox(height: top + 52),
                        const Expanded(child: _HomeMenu()),
                        const Disclaimer(),
                      ],
                    )
                  : failed
                      ? _LoadError(key: const ValueKey('error'), onRetry: _retry)
                      : const Center(
                          key: ValueKey('loading'),
                          // Matches the web splash ball, so the hand-off from
                          // the browser to Flutter is seamless.
                          child: DexSpinningBall(size: 64),
                        ),
            ),
          ),
          if (ready) ...[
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
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(kDexBallAsset, width: 64, height: 64),
            const SizedBox(height: 16),
            const Text(
              "Couldn't load Oak's Legacy.",
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: kDexCream, fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: kDexMuted, fontSize: 14),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: kDexConfirm,
                foregroundColor: kDexConfirmInk,
                minimumSize: const Size(140, 46),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Try again',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
          ],
        ),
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
