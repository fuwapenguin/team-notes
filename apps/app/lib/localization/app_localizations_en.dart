// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Team Notes';

  @override
  String get retry => 'Try again';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get close => 'Close';

  @override
  String get stateErrorTitle => 'Something went wrong';

  @override
  String get fieldRequired => 'This field is required.';

  @override
  String fieldTooLong(int max) {
    return 'Use at most $max characters.';
  }

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Password';

  @override
  String get confirmPasswordLabel => 'Repeat password';

  @override
  String get displayNameLabel => 'Your name';

  @override
  String get emailInvalid => 'Enter a valid email address.';

  @override
  String passwordTooShort(int min) {
    return 'Use at least $min characters.';
  }

  @override
  String get passwordsDoNotMatch => 'The passwords do not match.';

  @override
  String get signInTitle => 'Sign in';

  @override
  String get signInButton => 'Sign in';

  @override
  String get signInNoAccount => 'No account yet? Create one';

  @override
  String get signUpTitle => 'Create an account';

  @override
  String get signUpButton => 'Create account';

  @override
  String get signUpHaveAccount => 'Already have an account? Sign in';

  @override
  String get signOut => 'Sign out';

  @override
  String get verifyEmailTitle => 'Verify your email';

  @override
  String verifyEmailBody(String email) {
    return 'Open the verification link we emailed to $email. Once your email is verified you can use Team Notes, and teams can add you.';
  }

  @override
  String get verifyEmailBodyNoAddress =>
      'Open the verification link we emailed to you. Once your email is verified you can use Team Notes, and teams can add you.';

  @override
  String get verifyEmailSpamHint => 'No email? Check your spam folder or send a new link.';

  @override
  String get verifyEmailConfirmButton => 'I\'ve verified my email';

  @override
  String get verifyEmailResendButton => 'Send a new link';

  @override
  String verifyEmailResendCooldown(int seconds) {
    return 'Send a new link in $seconds s';
  }

  @override
  String get verifyEmailSent => 'A new link is on its way.';

  @override
  String get verifyEmailAccountButton => 'Account and data';

  @override
  String get teamsTitle => 'Your teams';

  @override
  String get teamsEmptyTitle => 'No teams yet';

  @override
  String get teamsEmptyBody => 'Create a team to start sharing notes.';

  @override
  String get teamsLoadError => 'Your teams could not be loaded.';

  @override
  String get createTeamButton => 'New team';

  @override
  String get createTeamTitle => 'New team';

  @override
  String get teamNameLabel => 'Team name';

  @override
  String get createTeamSubmit => 'Create';

  @override
  String get teamCreated => 'Team created.';

  @override
  String get teamRoleOwner => 'Owner';

  @override
  String get teamRoleEditor => 'Editor';

  @override
  String get teamRoleViewer => 'Viewer';

  @override
  String teamMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String get teamLoadError => 'This team could not be loaded.';

  @override
  String get teamGoneTitle => 'Team not available';

  @override
  String get teamGoneBody => 'This team no longer exists, or you are no longer a member.';

  @override
  String get backToTeams => 'Back to your teams';

  @override
  String get notesEmptyTitle => 'No notes yet';

  @override
  String get notesEmptyBodyWriter => 'Add the first note for your team.';

  @override
  String get notesEmptyBodyViewer => 'Notes your team adds appear here.';

  @override
  String get notesLoadError => 'The notes could not be loaded.';

  @override
  String get newNoteButton => 'New note';

  @override
  String get membersTooltip => 'Members';

  @override
  String get accountTooltip => 'Account';

  @override
  String get viewerReadOnlyNotice => 'You can read these notes. Ask the owner for editor access to write.';

  @override
  String get noteEditorNewTitle => 'New note';

  @override
  String get noteEditorEditTitle => 'Edit note';

  @override
  String get noteEditorReadTitle => 'Note';

  @override
  String get noteTitleLabel => 'Title';

  @override
  String get noteBodyLabel => 'Note';

  @override
  String get noteSaved => 'Note saved.';

  @override
  String get noteDeleted => 'Note deleted.';

  @override
  String get deleteNoteTooltip => 'Delete note';

  @override
  String get deleteNoteTitle => 'Delete this note?';

  @override
  String get deleteNoteBody => 'The note is removed for everyone in the team. This cannot be undone.';

  @override
  String get noteNotFound => 'This note no longer exists.';

  @override
  String noteUpdatedAt(String date) {
    return 'Updated $date';
  }

  @override
  String get membersTitle => 'Members';

  @override
  String get membersPrivacyNote => 'Profiles are private, so other members are shown by their account id.';

  @override
  String get memberYou => 'You';

  @override
  String get addMemberButton => 'Add member';

  @override
  String get addMemberTitle => 'Add a member';

  @override
  String get addMemberSubmit => 'Add';

  @override
  String get memberRoleLabel => 'Role';

  @override
  String get memberAdded => 'Member added.';

  @override
  String get removeMemberTooltip => 'Remove member';

  @override
  String get removeMemberTitle => 'Remove this member?';

  @override
  String get removeMemberBody => 'They lose access to the team\'s notes. The notes they wrote stay.';

  @override
  String get removeMemberConfirm => 'Remove';

  @override
  String get memberRemoved => 'Member removed.';

  @override
  String get leaveTeamButton => 'Leave team';

  @override
  String get leaveTeamTitle => 'Leave this team?';

  @override
  String get leaveTeamBody => 'You lose access to its notes. The owner can add you again.';

  @override
  String get leaveTeamConfirm => 'Leave';

  @override
  String get teamLeft => 'You left the team.';

  @override
  String get accountTitle => 'Account';

  @override
  String get accountLoadError => 'Your profile could not be loaded.';

  @override
  String get profileSection => 'Profile';

  @override
  String get privacySection => 'Your data';

  @override
  String get exportDataTitle => 'Export my data';

  @override
  String get exportDataBody => 'Get a copy of your profile, your teams and the notes you wrote.';

  @override
  String get exportDataButton => 'Export';

  @override
  String get exportReadyTitle => 'Your data';

  @override
  String exportSummary(int teams, int notes) {
    return 'Teams: $teams · Notes: $notes';
  }

  @override
  String get copyToClipboard => 'Copy';

  @override
  String get copiedToClipboard => 'Copied to the clipboard.';

  @override
  String get deleteAccountTitle => 'Delete my account';

  @override
  String get deleteAccountBody => 'Deletes your profile and the teams only you are in, removes you from other teams and anonymises the notes you wrote.';

  @override
  String get deleteAccountButton => 'Delete account';

  @override
  String get deleteAccountConfirmTitle => 'Delete your account?';

  @override
  String get deleteAccountConfirmBody => 'Your account and data are deleted for good. This cannot be undone.';

  @override
  String get deleteAccountConfirm => 'Delete for good';

  @override
  String get accountDeleted => 'Your account was deleted.';

  @override
  String get errorInvalidCredential => 'The email address or password is not right.';

  @override
  String get errorEmailAlreadyInUse => 'There is already an account with this email address.';

  @override
  String get errorWeakPassword => 'Choose a stronger password.';

  @override
  String get errorTooManyRequests => 'Too many attempts. Wait a moment and try again.';

  @override
  String get errorNotAuthenticated => 'Your session has ended. Sign in again.';

  @override
  String get errorRecentSignIn => 'Sign in again to confirm it is you.';

  @override
  String get errorEmailNotVerifiedYet => 'Your email is not verified yet. Open the link in the email first.';

  @override
  String get errorNetwork => 'No connection. Check your network and try again.';

  @override
  String get errorInvalidInput => 'Some input was not accepted. Check it and try again.';

  @override
  String get errorOperationKeyReused => 'This action was already sent with other details. Start it again.';

  @override
  String get errorNotTeamOwner => 'Only the team owner can do this.';

  @override
  String get errorRemoveNotAllowed => 'You are not allowed to remove this member.';

  @override
  String get errorMemberEmailNotFound => 'There is no account with this email address.';

  @override
  String get errorAlreadyMember => 'This person is already a member.';

  @override
  String get errorMemberNotVerified => 'This person has not verified their email yet.';

  @override
  String get errorMemberNotFound => 'This person is no longer a member.';

  @override
  String get errorCannotRemoveOwner => 'The team owner cannot be removed.';

  @override
  String get errorMemberLookupFailed => 'The account could not be looked up. Try again.';

  @override
  String errorOwnsTeamWithMembers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You own $count teams that still have other members. Remove them first, then delete your account.',
      one: 'You own a team that still has other members. Remove them first, then delete your account.',
    );
    return '$_temp0';
  }

  @override
  String get errorAccountDeletionIncomplete => 'Your data was deleted, but removing the sign-in did not finish. Try again to complete it.';

  @override
  String get errorPermissionDenied => 'You do not have access to this.';

  @override
  String get errorTeamNotFound => 'This team no longer exists.';

  @override
  String get errorTeamDataInvalid => 'This team\'s data is damaged and cannot be changed.';

  @override
  String errorTeamNameInvalid(int max) {
    return 'Enter a team name of at most $max characters.';
  }

  @override
  String errorNoteTitleInvalid(int max) {
    return 'Enter a title of at most $max characters.';
  }

  @override
  String get errorUnexpected => 'Something went wrong. Try again.';

  @override
  String get routeNotFoundTitle => 'Page not found';

  @override
  String get routeNotFoundBody => 'This page does not exist.';

  @override
  String get misconfiguredBuildTitle => 'This build cannot connect';

  @override
  String get misconfiguredBuildBody =>
      'It points at a demo Firebase project, which exists only on the local emulators, but it was built without them. Rebuild it with USE_EMULATOR=true or point it at a real Firebase project.';

  @override
  String get discardChangesTitle => 'Discard changes?';

  @override
  String get discardChangesBody => 'Your changes to this note are not saved yet.';

  @override
  String get discardChangesKeepEditing => 'Keep editing';

  @override
  String get discardChangesConfirm => 'Discard';

  @override
  String get noteCreateNotAllowedTitle => 'You can\'t add notes to this team';

  @override
  String get noteCreateNotAllowedBody => 'You can read this team\'s notes. Ask the owner for editor access to add notes.';

  @override
  String get backToTeam => 'Back to the team';

  @override
  String get renameTeamTooltip => 'Rename team';

  @override
  String get renameTeamTitle => 'Rename team';

  @override
  String get teamRenamed => 'Team renamed.';

  @override
  String get deleteTeamTooltip => 'Delete team';

  @override
  String get deleteTeamTitle => 'Delete this team?';

  @override
  String get deleteTeamBody => 'The team, all its notes and its audit log are deleted for good. This cannot be undone.';

  @override
  String get deleteTeamConfirm => 'Delete team';

  @override
  String get teamDeleted => 'Team deleted.';

  @override
  String get deleteTeamBlockedTitle => 'Remove the other members first';

  @override
  String get deleteTeamBlockedBody =>
      'A team can only be deleted when you are its only member. Remove the other members on the members screen, then delete the team.';

  @override
  String get deleteTeamBlockedMembersButton => 'Go to members';

  @override
  String get errorTeamHasOtherMembers => 'Remove the other members first, then delete the team.';
}
