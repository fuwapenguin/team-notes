import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/flavor_config.dart';
import 'package:team_notes/localization/app_localizations.dart';
import 'package:team_notes/localization/tn_localizations_delegates.dart';
import 'package:team_notes/presentation/routing/startup_account_check.dart';
import 'package:team_notes/presentation/routing/tn_router.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

class TnApp extends ConsumerWidget {
  const TnApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(startupAccountCheckProvider);
    return MaterialApp.router(
      title: ref.watch(flavorConfigProvider).appTitle,
      theme: TnTheme.light,
      darkTheme: TnTheme.dark,
      localizationsDelegates: tnLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(tnRouterProvider),
    );
  }
}
