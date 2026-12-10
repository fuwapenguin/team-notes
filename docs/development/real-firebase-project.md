# A real Firebase project

How to move the app and backend from the emulators to Firebase projects you own. Which project belongs to which branch is in [deployment.md](deployment.md#environments).

The app ships with emulator-only options in `apps/app/lib/data/firebase/firebase_options_emulator.dart`: a `demo-` project id and placeholder keys. Firebase treats a `demo-` project as one with no live resources, so the keys open nothing; they are safe to publish and work only against the emulators.

To point the app at a real Firebase project (with flavors, once per flavor and project, as in [flavors.md](flavors.md#point-a-flavor-at-a-real-firebase-project)):

1. Create the project and enable Email/Password sign-in, Firestore and Cloud Functions in region `europe-west4`.
2. Generate one options file per flavor with the FlutterFire CLI, from `apps/app`, using the per-flavor `flutterfire configure` command in [flavors.md](flavors.md#point-a-flavor-at-a-real-firebase-project) (`firebase_options_dev.dart`, `firebase_options_staging.dart`, `firebase_options_prod.dart`).
3. In `apps/app/lib/flavor_config.dart`, import each file with a prefix (`as dev_options`, `as staging_options`, `as prod_options`; all three define `DefaultFirebaseOptions`), give the flavor `dev_options.DefaultFirebaseOptions.currentPlatform` (and so on) instead of `emulatorFirebaseOptions`, and set its `useEmulators` to `false`. The configs are already `static final`, so the getter compiles there.
4. Deploy the rules and functions from `apps/backend/` to that project.

Firebase web and mobile API keys identify the project; they are not secrets, but restrict them in the Google Cloud console and add App Check. [production-checklist.md](production-checklist.md) lists what a real deployment adds.

