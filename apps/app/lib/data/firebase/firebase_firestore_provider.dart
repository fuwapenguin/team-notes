import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/firebase/firebase_emulators.dart';
import 'package:team_notes/flavor_config.dart';

part 'firebase_firestore_provider.g.dart';

/// The only place that obtains Firestore, so settings apply before any use and tests can override it.
@Riverpod(keepAlive: true)
FirebaseFirestore firebaseFirestore(Ref ref) {
  final config = ref.watch(flavorConfigProvider);
  final firestore = FirebaseFirestore.instance;
  // Memory only on the emulators: emulator data must not linger in a device cache.
  if (usesLocalEmulators(config: config)) firestore.settings = const Settings(persistenceEnabled: false);
  pointFirestoreAtEmulator(firestore: firestore, config: config);
  return firestore;
}
