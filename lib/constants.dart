import 'package:oaks_legacy/models/news.dart';
import 'package:oaks_legacy/models/preferences.dart';
import 'package:oaks_legacy/models/flag.dart';
import 'models/pokemon.dart';

/// The backend (Blowar's BFF). Set with --dart-define-from-file, see README.
const String kApiUrl =
    String.fromEnvironment('API_URL', defaultValue: 'http://localhost:3000');
const String kApiKey = String.fromEnvironment('API_KEY');
const String kAppKey = 'oaks';

/// The web app in Firebase (project settings, "Your apps"). These are public
/// identifiers, not secrets. Without them nobody can sign in.
const String kFirebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
const String kFirebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
const String kFirebaseProject =
    String.fromEnvironment('FIREBASE_PROJECT', defaultValue: 'daedalus-apps');

/// The site that runs the sign-in window. Online this is the app's own address
/// (vercel.json passes it on to Firebase), so that no browser blocks it.
const String kFirebaseAuthDomain = String.fromEnvironment(
    'FIREBASE_AUTH_DOMAIN',
    defaultValue: '$kFirebaseProject.firebaseapp.com');

/// Only needed once the backend asks for terms to be accepted.
const String kTermsUrl = String.fromEnvironment('TERMS_URL');

const String kImagesRoot = 'images/';

const kDonateLink = 'https://buymeacoffee.com/phoboslegacy';

const String kBootstrapKey = 'bootstrap';

const String kValueNotFound = "?";

List<Pokemon> kPokedex = [];

/// Loaded at start-up.
Preferences kPreferences = Preferences();
Flags kFlags = const Flags();
List<News> kNews = const [];

List<double> kBreakpoints = [768, 1024, 1440];
