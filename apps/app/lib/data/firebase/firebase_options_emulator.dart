import 'package:firebase_core/firebase_core.dart';

// Emulator-only dummies, not credentials: a `demo-` project has no live resources (see README).
const FirebaseOptions emulatorFirebaseOptions = FirebaseOptions(
  apiKey: 'demo-api-key',
  appId: '1:000000000000:web:0000000000000000000000',
  messagingSenderId: '000000000000',
  projectId: 'demo-team-notes',
);
