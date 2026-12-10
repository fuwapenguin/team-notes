import 'package:team_notes/domain/team/team_role.dart';
import 'package:team_notes/localization/app_localizations.dart';

String teamRoleLabel({required AppLocalizations loc, required TeamRole role}) => switch (role) {
  TeamRole.owner => loc.teamRoleOwner,
  TeamRole.editor => loc.teamRoleEditor,
  TeamRole.viewer => loc.teamRoleViewer,
};
