import 'package:flutter/widgets.dart';
import 'package:team_notes/localization/app_localizations.dart';

extension LocalizationContext on BuildContext {
  AppLocalizations get loc => AppLocalizations.of(this);
}
