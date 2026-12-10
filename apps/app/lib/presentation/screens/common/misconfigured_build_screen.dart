import 'package:material_ui/material_ui.dart';
import 'package:team_notes/localization/app_localizations.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/localization/tn_localizations_delegates.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';
import 'package:team_notes/presentation/widgets/page/tn_state.dart';
import 'package:team_notes/presentation/widgets/scaffolds/tn_scaffold.dart';

/// Runs instead of the app when the build cannot reach any backend, so a release shows why rather than a blank screen.
class MisconfiguredBuildApp extends StatelessWidget {
  const MisconfiguredBuildApp({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: title,
      theme: TnTheme.light,
      darkTheme: TnTheme.dark,
      localizationsDelegates: tnLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const MisconfiguredBuildScreen(),
    );
  }
}

class MisconfiguredBuildScreen extends StatelessWidget {
  const MisconfiguredBuildScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TnScaffold(
      title: context.loc.appTitle,
      body: TnState.empty(
        title: context.loc.misconfiguredBuildTitle,
        body: context.loc.misconfiguredBuildBody,
        icon: Icons.cloud_off_outlined,
      ),
    );
  }
}
