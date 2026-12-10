# Flavors

The app has three flavors: `dev`, `staging` and `prod`. Each one is a separate build of the same code, meant for its own Firebase project. How the flavors move through branches and stores is in [deployment.md](deployment.md).

In this template all three flavors use the emulator-only Firebase options (`apps/app/lib/data/firebase/firebase_options_emulator.dart`) with `useEmulators: true` (`apps/app/lib/flavor_config.dart`), so they all talk to the local emulators. Android and web have the flavors; iOS does not have its schemes yet (see [Add the iOS schemes](#add-the-ios-schemes)).

## Why flavors

- **Separate projects.** Each flavor points at its own Firebase project, so a test in dev cannot change staging or production data.
- **Side by side.** Each Android flavor has its own application id and name, so dev, staging and prod can be installed on one phone at the same time.
- **No test data in production.** Testers use staging; production holds only real users.

## The names

| Flavor | Entry point | Android application id | App name | Branch | Firebase project (`.firebaserc` alias) |
|---|---|---|---|---|---|
| `dev` | `lib/main_dev.dart` (also `lib/main.dart`) | `dev.example.team_notes.dev` | Team Notes Dev | `dev` | `development` |
| `staging` | `lib/main_staging.dart` | `dev.example.team_notes.stg` | Team Notes Staging | `staging` | `staging` |
| `prod` | `lib/main_prod.dart` | `dev.example.team_notes` | Team Notes | `main` | `production` |

The project ids behind the aliases are in `apps/backend/.firebaserc`. They start with `demo-`, the prefix Firebase uses for demo projects that only the emulators serve; replace them with your real project ids.

## How they are wired

- **Dart:** `lib/flavor_config.dart` holds one `FlavorConfig` per flavor (app title, Firebase options, `useEmulators`). Each `lib/main_<flavor>.dart` calls `bootstrap(config: FlavorConfig.<flavor>)` (`lib/bootstrap.dart`), which initialises Firebase with that config and hands it to the app through `flavorConfigProvider`. `lib/main.dart` runs `main_dev.dart`.
- **Android:** `apps/app/android/app/build.gradle.kts` declares `productFlavors` `dev`, `staging` and `prod` (dimension `default`) with `applicationIdSuffix` `.dev`, `.stg` and none, and the launcher name as a `resValue` `app_name`.
- **Web:** web has no native flavors; the entry point picks the flavor (`-t lib/main_<flavor>.dart`). `web/manifest.json` (`name`, `short_name`) and `web/index.html` (`<title>`, `apple-mobile-web-app-title`) say "Team Notes" for every flavor, so installed PWAs of two flavors cannot be told apart, and the tab title shows "Team Notes" until Flutter sets the flavor title. Give each flavor its own manifest and title (for example by copying them in the web build step) if testers install more than one.
- **iOS:** needs one Xcode scheme per flavor; not built yet.

## Run each flavor

From `apps/app`, with the emulators running (`npm run serve` in `apps/backend/functions`):

```bash
# Android emulator
flutter run --flavor dev -t lib/main_dev.dart -d emulator-5554 --dart-define=EMULATOR_HOST=10.0.2.2
flutter run --flavor staging -t lib/main_staging.dart -d emulator-5554 --dart-define=EMULATOR_HOST=10.0.2.2
flutter run --flavor prod -t lib/main_prod.dart -d emulator-5554 --dart-define=EMULATOR_HOST=10.0.2.2

# Web
flutter run -d chrome -t lib/main_dev.dart
flutter run -d chrome -t lib/main_staging.dart
flutter run -d chrome -t lib/main_prod.dart
```

On Android, pass `--flavor` every time unless `pubspec.yaml` sets a `default-flavor` under `flutter:`; with product flavors and no default, Gradle has no build to pick.

## Point a flavor at a real Firebase project

Do this once per flavor, from `apps/app`. Create the three projects first (Email/Password sign-in, Firestore, Cloud Functions in `europe-west4`; see the [production checklist](production-checklist.md)).

1. Install the FlutterFire CLI: `dart pub global activate flutterfire_cli`.
2. Generate one options file per flavor. The FlutterFire CLI has no flavor flag; you run it once per project with that flavor's ids:

   ```bash
   flutterfire configure --yes \
     --project=<dev-project-id> \
     --platforms=android,ios,web \
     --android-package-name=dev.example.team_notes.dev \
     --ios-bundle-id=dev.example.teamNotes.dev \
     --out=lib/data/firebase/firebase_options_dev.dart
   ```

   Repeat for staging (`.stg`, `firebase_options_staging.dart`) and prod (no suffix, `firebase_options_prod.dart`). iOS bundle ids cannot contain `_`, so iOS uses `dev.example.teamNotes` (the id already in the Xcode project).
3. In `lib/flavor_config.dart`, import each generated file with its own prefix, because all three define a class named `DefaultFirebaseOptions`:

   ```dart
   import 'package:team_notes/data/firebase/firebase_options_dev.dart' as dev_options;
   import 'package:team_notes/data/firebase/firebase_options_staging.dart' as staging_options;
   import 'package:team_notes/data/firebase/firebase_options_prod.dart' as prod_options;
   ```

   Then give that flavor's `FlavorConfig` `firebaseOptions: dev_options.DefaultFirebaseOptions.currentPlatform` (or `staging_options`, `prod_options`) instead of `emulatorFirebaseOptions`, and set `useEmulators: false`. The configs are `static final`, not `const`, because `currentPlatform` is a getter.
4. The emulators are used only when the flavor's `useEmulators` is true and the build asks for them with `USE_EMULATOR` (`lib/data/firebase/firebase_emulators.dart`). `USE_EMULATOR` defaults to on in debug builds and off in profile and release builds; an explicit `--dart-define=USE_EMULATOR=true` turns it on in a profile or release build, and `=false` turns it off in debug. A flavor with `useEmulators: false` never uses them. A build whose Firebase project id starts with `demo-` but does not use the emulators stops at startup (`lib/bootstrap.dart`): it shows a "cannot connect" screen and throws a `StateError`, instead of sending requests for a demo project to Google.
5. Put the real project ids in `apps/backend/.firebaserc` and deploy the rules and functions to each project ([deployment.md](deployment.md)).

`flutterfire configure` may also write `android/app/google-services.json`, an iOS `GoogleService-Info.plist` and a `firebase.json` in `apps/app`. The app initialises Firebase from the Dart options file, so it does not need them; if you keep the Google Services Gradle plugin, it needs one `google-services.json` per flavor in `android/app/src/<flavor>/`. Firebase API keys identify a project and are not secrets, but restrict them in the Google Cloud console and add App Check.

## Add the iOS schemes

Flutter maps `--flavor <name>` to an Xcode scheme of that name and to build configurations named `<Configuration>-<name>`, all lowercase flavor names. On a Mac, open `apps/app/ios/Runner.xcworkspace` in Xcode.

1. **Build configurations.** Runner project, Info tab, Configurations: duplicate `Debug`, `Release` and `Profile` once per flavor and name them `Debug-dev`, `Release-dev`, `Profile-dev`, `Debug-staging`, `Release-staging`, `Profile-staging`, `Debug-prod`, `Release-prod`, `Profile-prod`. Keep the original three; Flutter still uses them for a run without `--flavor`.
2. **Schemes.** Product, Scheme, Manage Schemes: duplicate `Runner` three times and name the copies `dev`, `staging` and `prod`. In each scheme set Run and Test to `Debug-<flavor>`, Profile to `Profile-<flavor>`, Analyze to `Debug-<flavor>` and Archive to `Release-<flavor>`. Tick **Shared**, so the schemes are saved in `Runner.xcodeproj/xcshareddata/xcschemes` and reach CI.
3. **Bundle ids.** Runner target, Build Settings, Product Bundle Identifier per configuration: `dev.example.teamNotes.dev` for the `-dev` ones, `dev.example.teamNotes.stg` for `-staging`, `dev.example.teamNotes` for `-prod`.
4. **Display names.** Add a user-defined build setting `APP_DISPLAY_NAME` on the Runner target per configuration (`Team Notes Dev`, `Team Notes Staging`, `Team Notes`). In `ios/Runner/Info.plist` set `CFBundleDisplayName` to `$(APP_DISPLAY_NAME)`. iOS cuts long home-screen names, so check that two installed flavors are still told apart.
5. **xcconfig files (optional, keeps settings out of `project.pbxproj`).** Create `ios/Flutter/dev.xcconfig`, `staging.xcconfig` and `prod.xcconfig` with the bundle id and display name, plus a debug and release variant that `#include` the matching `Debug.xcconfig` or `Release.xcconfig`. Set each new configuration's base configuration (Info tab, Configurations) to its file. If CocoaPods is used, also include the matching `Pods-Runner.<config>.xcconfig` and map the new configurations in the `Podfile` (`project 'Runner', {'Debug-dev' => :debug, 'Release-dev' => :release, ...}`).
6. **Signing.** Per configuration, pick the team and provisioning profile for that bundle id. Register each bundle id in the Apple Developer portal first; each one is its own App Store Connect record.
7. **Firebase.** Run `flutterfire configure` per flavor (above) with the iOS bundle id of that flavor.
8. **Check.** `flutter build ios --flavor staging -t lib/main_staging.dart --no-codesign` builds `Release-staging`; `flutter run --flavor dev -t lib/main_dev.dart` runs on a simulator. Install two flavors on one simulator to confirm they live side by side.

Source for the naming rules: the Flutter guide "Set up flavors for iOS and macOS" (docs.flutter.dev/deployment/flavors-ios).
