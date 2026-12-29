import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:oaks_legacy/components/dex_icon_button.dart';
import 'package:oaks_legacy/components/dex_toast.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/data/session.dart';
import 'package:oaks_legacy/data/sign_in.dart';
import 'package:oaks_legacy/pokedex/dex_data.dart';
import 'package:oaks_legacy/screens/merge_screen.dart';
import 'package:oaks_legacy/utils/functions.dart';
import 'package:url_launcher/url_launcher.dart';

/// The account button on the home screen, with its panel.
class PkmAccountIcon extends StatefulWidget {
  const PkmAccountIcon({super.key});

  @override
  State<PkmAccountIcon> createState() => _PkmAccountIconState();
}

class _PkmAccountIconState extends State<PkmAccountIcon> {
  bool _open = false;

  /// The sign-in window has to open right after the tap, or browsers block it.
  /// So everything it needs is loaded when the panel opens.
  bool _ready = false;
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    if (SignIn.isReturning) _finish(SignIn.resume);
  }

  void _toggle() {
    setState(() {
      _open = !_open;
      _problem = null;
    });
    if (_open && !isUserLogged && !_ready) _prepare();
  }

  Future<void> _prepare() async {
    if (!SignIn.identity.isSetUp) return;
    setState(() => _problem = null);
    try {
      await SignIn.identity.prepare();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = "Couldn't reach the sign-in service.");
      }
    }
  }

  void _signIn(IdentityProvider provider) =>
      _finish((accept) => SignIn.start(provider, accept));

  Future<void> _finish(
      Future<bool> Function(Future<bool> Function() acceptTerms) signIn) async {
    final toast = DexToast.of(context);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final done = await signIn(_acceptTerms);
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (done) _open = false;
      });
      if (!done) return;
      toast.show('Signed in.', kind: DexToastKind.success);
      await openMerge(context, onlyIfNeeded: true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _open = true;
        _problem = errorText(error);
      });
      if (!_ready) _prepare();
    }
  }

  Future<bool> _acceptTerms() async {
    if (!mounted) return false;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: kDexSheet,
            title: const Text('Terms of use',
                style: TextStyle(color: kDexCream)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Accept the terms of use to sign in.',
                    style: TextStyle(color: kDexMuted)),
                TextButton(
                  onPressed: () => launchUrl(Uri.parse(kTermsUrl)),
                  child: const Text('Read the terms'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Accept'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _signOut() async {
    final toast = DexToast.of(context);
    setState(() => _open = false);
    try {
      await DataManager.signOut();
      toast.show('Logged out. You now see the data on this device.');
    } catch (error) {
      toast.show(errorText(error), kind: DexToastKind.error);
    }
  }

  void _merge() {
    setState(() => _open = false);
    openMerge(context);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final panel = width < 360 ? width - 24 : 320.0;
    return SizedBox(
      width: _open ? panel : 44,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DexIconButton(
            tooltip: _open
                ? 'Close'
                : isUserLogged
                    ? 'Account'
                    : 'Sign in',
            icon: _open ? Icons.close : Icons.person_outline,
            color: isUserLogged && !_open ? kDexMint : kDexCream,
            onTap: _toggle,
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Material(
                color: kDexPanel,
                elevation: 16,
                shadowColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0x24FFFADE)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: isUserLogged ? _account() : _loggedOut(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _loggedOut() {
    if (!SignIn.identity.isSetUp) {
      return const Text("Signing in isn't set up in this version.",
          style: TextStyle(color: kDexMuted, height: 1.35));
    }
    final enabled = _ready && !_busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Sign in',
            style: TextStyle(
                color: kDexCream, fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text(
          'Keep your trackers and lists in your account and use them on all '
          'your devices.',
          style: TextStyle(color: kDexMuted, height: 1.35),
        ),
        const SizedBox(height: 12),
        _provider(
          'Continue with Google',
          Image.asset('images/google.png', width: 20, height: 20),
          enabled ? () => _signIn(IdentityProvider.google) : null,
        ),
        const SizedBox(height: 8),
        _provider(
          'Continue with Apple',
          const FaIcon(FontAwesomeIcons.apple, size: 21, color: Colors.black),
          enabled ? () => _signIn(IdentityProvider.apple) : null,
        ),
        if (_problem != null) ...[
          const SizedBox(height: 10),
          Text(_problem!, style: const TextStyle(color: Color(0xFFFF8A80))),
          if (!_ready)
            TextButton(
              onPressed: _prepare,
              style: TextButton.styleFrom(foregroundColor: kDexCream),
              child: const Text('Try again',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      ],
    );
  }

  Widget _provider(String label, Widget logo, VoidCallback? onPressed) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        disabledBackgroundColor: Colors.white38,
        disabledForegroundColor: Colors.black54,
        minimumSize: const Size.fromHeight(44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(width: 22, child: Center(child: logo)),
          const SizedBox(width: 10),
          Flexible(
            child: Text(label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _account() {
    final email = Session.current?.email;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Signed in',
            style: TextStyle(
                color: kDexCream, fontSize: 16, fontWeight: FontWeight.w800)),
        if (email != null && email.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(email, style: const TextStyle(color: kDexMuted)),
        ],
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _merge,
          style: FilledButton.styleFrom(
              backgroundColor: kDexConfirm, foregroundColor: kDexConfirmInk),
          child: const Text("Add this device's data",
              style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        TextButton(
          onPressed: _signOut,
          style: TextButton.styleFrom(foregroundColor: kDexCream),
          child: const Text('Log out',
              style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
