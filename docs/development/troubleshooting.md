# Troubleshooting

Running on Android emulators and devices, and known local problems with their fixes.

## Android emulator and devices

A debug build connects to the emulators on `127.0.0.1` by default. On the Android emulator the host machine is `10.0.2.2`:

```bash
flutter run --flavor dev -t lib/main_dev.dart -d emulator-5554 --dart-define=EMULATOR_HOST=10.0.2.2
```

The debug Android manifest allows cleartext traffic for this; release builds do not. The app refuses any other `EMULATOR_HOST`, so sign-ins never cross a network in plain HTTP. On a physical Android device over USB, forward the ports and keep the default host:

```bash
adb reverse tcp:9099 tcp:9099 && adb reverse tcp:8080 tcp:8080 && adb reverse tcp:5001 tcp:5001
```

## Functions fail to load in the emulator

If the emulator terminal shows `Failed to load function definition from source ... Timeout after 10000` (a busy machine, for example while Flutter compiles), the app's calls to the functions fail. Run `npm run build` in `apps/backend/functions` to make the emulator load them again, or start it with a longer limit in seconds: `FUNCTIONS_DISCOVERY_TIMEOUT=30 npm run serve`.

## Android build fails on Windows: different roots

On Windows, an Android build can fail with `Could not close incremental caches` and, further down the stack trace, `this and base files have different roots`. That happens when the project and the pub cache (by default `%LOCALAPPDATA%\Pub\Cache`) are on different drives: Kotlin's incremental compiler cannot relate paths across drives. Either keep both on one drive (set `PUB_CACHE` to a folder on the project's drive and run `flutter pub get` again), or turn off Kotlin incremental builds for your machine only by adding `kotlin.incremental=false` to `%USERPROFILE%\.gradle\gradle.properties`.
