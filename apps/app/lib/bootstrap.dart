import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/data/firebase/firebase_emulators.dart';
import 'package:team_notes/data/helpers/provider_retry.dart';
import 'package:team_notes/flavor_config.dart';
import 'package:team_notes/presentation/screens/common/misconfigured_build_screen.dart';
import 'package:team_notes/presentation/tn_app.dart';

Future<void> bootstrap({required FlavorConfig config}) async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  final misconfiguration = emulatorMisconfiguration(config: config);
  if (misconfiguration != null) {
    runApp(ProviderScope(child: MisconfiguredBuildApp(title: config.appTitle)));
    throw misconfiguration;
  }
  await Firebase.initializeApp(options: config.firebaseOptions);
  await connectLocalEmulators(config: config);
  runApp(ProviderScope(retry: tnProviderRetry, overrides: [flavorConfigProvider.overrideWithValue(config)], child: const TnApp()));
}
