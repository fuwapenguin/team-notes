import 'package:material_ui/material_ui.dart';
import 'package:team_notes/localization/app_localizations.dart';

// gen-l10n's AppLocalizations.localizationsDelegates carry the SDK Material delegates; material_ui widgets read their own.
const List<LocalizationsDelegate<dynamic>> tnLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
