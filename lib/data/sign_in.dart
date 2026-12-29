import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/data_manager.dart';
import 'package:oaks_legacy/data/file_manager.dart';
import 'package:oaks_legacy/data/installed_app.dart';

enum IdentityProvider { google, apple }

/// Proves who someone is. Replaced in tests.
abstract interface class Identity {
  bool get isSetUp;

  /// Loads what [prove] needs. Safe to call again.
  Future<void> prepare();

  /// Asks Google or Apple. Null when the person changed their mind, or when
  /// the whole page went there; [returned] then has the answer.
  Future<String?> prove(IdentityProvider provider);
  Future<String?> returned();

  /// The app keeps its own login, so this one can go.
  Future<void> forget();
}

/// Signs in with Google or Apple and swaps that for a login of the backend.
class SignIn {
  static Identity identity = FirebaseIdentity();

  /// True when the page was opened by Google or Apple sending someone back.
  static bool get isReturning => FileManager.get(_leftKey).isNotEmpty;
  static const _leftKey = 'signing_in';

  static Future<bool> start(IdentityProvider provider,
          Future<bool> Function() acceptTerms) async =>
      _exchange(await identity.prove(provider), acceptTerms);

  static Future<bool> resume(Future<bool> Function() acceptTerms) async {
    FileManager.delete(_leftKey);
    await identity.prepare();
    return _exchange(await identity.returned(), acceptTerms);
  }

  /// False when nobody was signed in and there is nothing to explain.
  static Future<bool> _exchange(
      String? proof, Future<bool> Function() acceptTerms) async {
    if (proof == null) return false;
    try {
      var answer = await _access(proof);
      if (answer['code'] == 'TERMS_ACCEPTANCE_REQUIRED') {
        if (kTermsUrl.isEmpty) {
          throw Exception(
              "There are new terms of use that this version can't show yet.");
        }
        if (!await acceptTerms()) return false;
        await DataManager.api.post('/api/legal/consent', {
          'idToken': proof,
          'termsVersion': answer['requiredTermsVersion'],
          'language': 'en',
        });
        answer = await _access(proof);
      }
      final token = answer['authToken'];
      if (token is! String) throw Exception("Couldn't sign in. Try again.");
      await DataManager.signIn(token);
      return true;
    } finally {
      await identity.forget().catchError((_) {});
    }
  }

  static Future<Map<String, dynamic>> _access(String proof) async =>
      await DataManager.api.post('/api/auth/access', {
        'idToken': proof,
        'platform': 'web',
        'language': 'en',
      });
}

class FirebaseIdentity implements Identity {
  static const _closed = {
    'popup-closed-by-user',
    'cancelled-popup-request',
    'user-cancelled',
  };

  @override
  bool get isSetUp => kFirebaseApiKey.isNotEmpty && kFirebaseAppId.isNotEmpty;

  FirebaseAuth get _auth => FirebaseAuth.instance;

  @override
  Future<void> prepare() async {
    if (Firebase.apps.isNotEmpty) return;
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: kFirebaseApiKey,
        appId: kFirebaseAppId,
        messagingSenderId: '',
        projectId: kFirebaseProject,
        authDomain: kFirebaseAuthDomain,
      ),
    );
  }

  @override
  Future<String?> prove(IdentityProvider provider) async {
    final AuthProvider ask = switch (provider) {
      IdentityProvider.google => GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'}),
      IdentityProvider.apple => AppleAuthProvider()
        ..addScope('email')
        ..addScope('name'),
    };
    try {
      // An app on an iPhone's home screen opens the window, but never hears
      // back from it.
      if (isInstalledOnIos && _canLeave) return await _leave(provider, ask);
      return await _token(await _auth.signInWithPopup(ask));
    } on FirebaseAuthException catch (error) {
      if (_closed.contains(error.code)) return null;
      if ((error.code == 'popup-blocked' ||
              error.code == 'operation-not-supported-in-this-environment') &&
          _canLeave) {
        return _leave(provider, ask);
      }
      throw _explain(error);
    }
  }

  /// Going to Google or Apple with the whole page only works when the sign-in
  /// runs on the app's own address.
  bool get _canLeave => Uri.base.host == kFirebaseAuthDomain;

  Future<String?> _leave(IdentityProvider provider, AuthProvider ask) async {
    FileManager.save(SignIn._leftKey, provider.name);
    await _auth.signInWithRedirect(ask);
    return null;
  }

  @override
  Future<String?> returned() async {
    try {
      return await _token(await _auth.getRedirectResult());
    } on FirebaseAuthException catch (error) {
      if (_closed.contains(error.code)) return null;
      throw _explain(error);
    }
  }

  Future<String?> _token(UserCredential credential) async =>
      credential.user?.getIdToken();

  @override
  Future<void> forget() => _auth.signOut();

  Exception _explain(FirebaseAuthException error) =>
      Exception(switch (error.code) {
        'popup-blocked' =>
          'Your browser blocked the sign-in window. Allow pop-ups for this '
              'site and try again.',
        'network-request-failed' => "You're offline.",
        'account-exists-with-different-credential' =>
          'You already use this email with the other option. Sign in with '
              'that one.',
        'user-disabled' => 'This account is disabled.',
        'unauthorized-domain' || 'operation-not-allowed' =>
          "Signing in isn't set up for this site yet.",
        _ => "Couldn't sign in. Try again. (${error.code})",
      });
}
