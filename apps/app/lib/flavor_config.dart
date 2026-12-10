import 'package:firebase_core/firebase_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/firebase/firebase_options_emulator.dart';

part 'flavor_config.g.dart';

enum Flavor { dev, staging, prod }

/// The Android application id suffix and launcher label of each flavor live in `android/app/build.gradle.kts`.
class FlavorConfig {
  FlavorConfig._({required this.flavor, required this.appTitle, required this.firebaseOptions, required this.useEmulators});

  // Every flavor runs on the emulators until it gets a real Firebase project: swap its options and emulator flag here.
  // Not localized on purpose: the window/task title must match the Android launcher label of the flavor.
  static final dev = FlavorConfig._(flavor: Flavor.dev, appTitle: 'Team Notes Dev', firebaseOptions: emulatorFirebaseOptions, useEmulators: true);
  static final staging = FlavorConfig._(flavor: Flavor.staging, appTitle: 'Team Notes Staging', firebaseOptions: emulatorFirebaseOptions, useEmulators: true);
  static final prod = FlavorConfig._(flavor: Flavor.prod, appTitle: 'Team Notes', firebaseOptions: emulatorFirebaseOptions, useEmulators: true);

  static FlavorConfig of({required Flavor flavor}) => switch (flavor) {
    Flavor.dev => dev,
    Flavor.staging => staging,
    Flavor.prod => prod,
  };

  final Flavor flavor;
  final String appTitle;
  final FirebaseOptions firebaseOptions;
  final bool useEmulators;
}

/// Set by the flavor entry point through `bootstrap`; a scope without the override has no flavor to run.
@Riverpod(keepAlive: true)
FlavorConfig flavorConfig(Ref ref) {
  throw StateError('flavorConfigProvider is overridden by bootstrap; start the app from lib/main_<flavor>.dart.');
}
