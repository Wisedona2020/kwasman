# flutter_firebase_app

Minimal Flutter app with Firebase initialized through `firebase_options.dart`.

## Setup

```bash
flutter pub get
```

Then generate the real Firebase options (this overwrites the placeholder
`lib/firebase_options.dart`):

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

`flutterfire configure` asks you to pick a Firebase project and writes
per-platform options for Android, iOS, web, macOS, Windows and Linux.

## Run

```bash
flutter run
```

## Notes

- `lib/firebase_options.dart` is a **placeholder** and is gitignored. It
  compiles so the project builds, but every value is `REPLACE_ME_*`.
- `firebase_core` is the only Firebase dependency. Add `firebase_auth`,
  `cloud_firestore`, etc. as you need them.
- `WidgetsFlutterBinding.ensureInitialized()` must run before
  `Firebase.initializeApp()` — it is already in `main()`.
