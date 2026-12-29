# Oak's Legacy

Create game trackers and find out more about Pokémon!

## Running it

The app reads its Pokémon, games, dexes and images from the catalog published by poke-service, which it finds through
Blowar's BFF.

1. Start Blowar's backend (BFF and poke-service).
2. Copy `env/dev.example.json` to `env/dev.json` and fill in the key. Git ignores that file.
3. Run it on port 5555, which the BFF accepts requests from:

```bash
flutter run -d chrome --web-port 5555 --dart-define-from-file=env/dev.json
```

Signing in needs `FIREBASE_API_KEY` and `FIREBASE_APP_ID` in the same file. They come from
the web app in Firebase's project settings. Without them the app runs logged out and saves in the browser.

`data/pokedex.json` is no longer part of the app. It is the source poke-service imports the catalog from.

## Tests

`flutter test` runs against a copy of the published catalog, `test/data/catalog.json.gz`. The expected trackers in
`test/tracker_data` are plain text. After an intended data change, rewrite them and review the difference:

```bash
UPDATE_TRACKERS=1 flutter test test/tracker_test.dart
```
