import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:team_notes/domain/constants/backend_functions.dart';
import 'package:team_notes/flavor_config.dart';

const bool _emulatorsRequested = bool.fromEnvironment('USE_EMULATOR', defaultValue: kDebugMode);
const String _emulatorHost = String.fromEnvironment('EMULATOR_HOST', defaultValue: '127.0.0.1');

// Ports from backend/firebase.json `emulators`.
const int _authPort = 9099;
const int _firestorePort = 8080;
const int _functionsPort = 5001;

// This machine, or the Android emulator's alias for it. Anywhere else would send sign-ins over plain HTTP.
const Set<String> _localHosts = {'127.0.0.1', 'localhost', '10.0.2.2', '[::1]'};

bool emulatorsInUse({required bool useEmulators, required bool requested}) => useEmulators && requested;

bool usesLocalEmulators({required FlavorConfig config}) => emulatorsInUse(useEmulators: config.useEmulators, requested: _emulatorsRequested);

/// A `demo-` project has no live resources, so without the emulators every Firebase call would fail.
StateError? demoProjectWithoutEmulatorsError({required String projectId, required bool emulatorsInUse}) {
  if (emulatorsInUse || !projectId.startsWith('demo-')) return null;
  return StateError(
    'Firebase project "$projectId" is a demo project, which exists only on the emulators, but this build does not use them. '
    'Build with --dart-define=USE_EMULATOR=true, or point the flavor at a real Firebase project (docs/development/flavors.md).',
  );
}

StateError? emulatorMisconfiguration({required FlavorConfig config}) => demoProjectWithoutEmulatorsError(
  projectId: config.firebaseOptions.projectId,
  emulatorsInUse: usesLocalEmulators(config: config),
);

void _assertLocalHost() {
  if (!_localHosts.contains(_emulatorHost)) {
    throw StateError('EMULATOR_HOST must be this machine (${_localHosts.join(', ')}), not $_emulatorHost.');
  }
}

/// Points Auth and Functions at the emulators; Firestore is pointed in its provider, before its settings apply.
Future<void> connectLocalEmulators({required FlavorConfig config}) async {
  if (!usesLocalEmulators(config: config)) return;
  _assertLocalHost();
  await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, _authPort);
  FirebaseFunctions.instanceFor(region: BackendFunctions.region).useFunctionsEmulator(_emulatorHost, _functionsPort);
}

void pointFirestoreAtEmulator({required FirebaseFirestore firestore, required FlavorConfig config}) {
  if (!usesLocalEmulators(config: config)) return;
  _assertLocalHost();
  firestore.useFirestoreEmulator(_emulatorHost, _firestorePort);
}
