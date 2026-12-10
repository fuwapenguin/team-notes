import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_nl.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'localization/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('nl')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Team Notes'**
  String get appTitle;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @stateErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get stateErrorTitle;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get fieldRequired;

  /// No description provided for @fieldTooLong.
  ///
  /// In en, this message translates to:
  /// **'Use at most {max} characters.'**
  String fieldTooLong(int max);

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @confirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Repeat password'**
  String get confirmPasswordLabel;

  /// No description provided for @displayNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get displayNameLabel;

  /// No description provided for @emailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get emailInvalid;

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least {min} characters.'**
  String passwordTooShort(int min);

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords do not match.'**
  String get passwordsDoNotMatch;

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInTitle;

  /// No description provided for @signInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInButton;

  /// No description provided for @signInNoAccount.
  ///
  /// In en, this message translates to:
  /// **'No account yet? Create one'**
  String get signInNoAccount;

  /// No description provided for @signUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Create an account'**
  String get signUpTitle;

  /// No description provided for @signUpButton.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get signUpButton;

  /// No description provided for @signUpHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get signUpHaveAccount;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @verifyEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your email'**
  String get verifyEmailTitle;

  /// No description provided for @verifyEmailBody.
  ///
  /// In en, this message translates to:
  /// **'Open the verification link we emailed to {email}. Once your email is verified you can use Team Notes, and teams can add you.'**
  String verifyEmailBody(String email);

  /// No description provided for @verifyEmailBodyNoAddress.
  ///
  /// In en, this message translates to:
  /// **'Open the verification link we emailed to you. Once your email is verified you can use Team Notes, and teams can add you.'**
  String get verifyEmailBodyNoAddress;

  /// No description provided for @verifyEmailSpamHint.
  ///
  /// In en, this message translates to:
  /// **'No email? Check your spam folder or send a new link.'**
  String get verifyEmailSpamHint;

  /// No description provided for @verifyEmailConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'I\'ve verified my email'**
  String get verifyEmailConfirmButton;

  /// No description provided for @verifyEmailResendButton.
  ///
  /// In en, this message translates to:
  /// **'Send a new link'**
  String get verifyEmailResendButton;

  /// No description provided for @verifyEmailResendCooldown.
  ///
  /// In en, this message translates to:
  /// **'Send a new link in {seconds} s'**
  String verifyEmailResendCooldown(int seconds);

  /// No description provided for @verifyEmailSent.
  ///
  /// In en, this message translates to:
  /// **'A new link is on its way.'**
  String get verifyEmailSent;

  /// No description provided for @verifyEmailAccountButton.
  ///
  /// In en, this message translates to:
  /// **'Account and data'**
  String get verifyEmailAccountButton;

  /// No description provided for @teamsTitle.
  ///
  /// In en, this message translates to:
  /// **'Your teams'**
  String get teamsTitle;

  /// No description provided for @teamsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No teams yet'**
  String get teamsEmptyTitle;

  /// No description provided for @teamsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Create a team to start sharing notes.'**
  String get teamsEmptyBody;

  /// No description provided for @teamsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Your teams could not be loaded.'**
  String get teamsLoadError;

  /// No description provided for @createTeamButton.
  ///
  /// In en, this message translates to:
  /// **'New team'**
  String get createTeamButton;

  /// No description provided for @createTeamTitle.
  ///
  /// In en, this message translates to:
  /// **'New team'**
  String get createTeamTitle;

  /// No description provided for @teamNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Team name'**
  String get teamNameLabel;

  /// No description provided for @createTeamSubmit.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get createTeamSubmit;

  /// No description provided for @teamCreated.
  ///
  /// In en, this message translates to:
  /// **'Team created.'**
  String get teamCreated;

  /// No description provided for @teamRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get teamRoleOwner;

  /// No description provided for @teamRoleEditor.
  ///
  /// In en, this message translates to:
  /// **'Editor'**
  String get teamRoleEditor;

  /// No description provided for @teamRoleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get teamRoleViewer;

  /// No description provided for @teamMemberCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 member} other{{count} members}}'**
  String teamMemberCount(int count);

  /// No description provided for @teamLoadError.
  ///
  /// In en, this message translates to:
  /// **'This team could not be loaded.'**
  String get teamLoadError;

  /// No description provided for @teamGoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Team not available'**
  String get teamGoneTitle;

  /// No description provided for @teamGoneBody.
  ///
  /// In en, this message translates to:
  /// **'This team no longer exists, or you are no longer a member.'**
  String get teamGoneBody;

  /// No description provided for @backToTeams.
  ///
  /// In en, this message translates to:
  /// **'Back to your teams'**
  String get backToTeams;

  /// No description provided for @notesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No notes yet'**
  String get notesEmptyTitle;

  /// No description provided for @notesEmptyBodyWriter.
  ///
  /// In en, this message translates to:
  /// **'Add the first note for your team.'**
  String get notesEmptyBodyWriter;

  /// No description provided for @notesEmptyBodyViewer.
  ///
  /// In en, this message translates to:
  /// **'Notes your team adds appear here.'**
  String get notesEmptyBodyViewer;

  /// No description provided for @notesLoadError.
  ///
  /// In en, this message translates to:
  /// **'The notes could not be loaded.'**
  String get notesLoadError;

  /// No description provided for @newNoteButton.
  ///
  /// In en, this message translates to:
  /// **'New note'**
  String get newNoteButton;

  /// No description provided for @membersTooltip.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get membersTooltip;

  /// No description provided for @accountTooltip.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountTooltip;

  /// No description provided for @viewerReadOnlyNotice.
  ///
  /// In en, this message translates to:
  /// **'You can read these notes. Ask the owner for editor access to write.'**
  String get viewerReadOnlyNotice;

  /// No description provided for @noteEditorNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New note'**
  String get noteEditorNewTitle;

  /// No description provided for @noteEditorEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit note'**
  String get noteEditorEditTitle;

  /// No description provided for @noteEditorReadTitle.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get noteEditorReadTitle;

  /// No description provided for @noteTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get noteTitleLabel;

  /// No description provided for @noteBodyLabel.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get noteBodyLabel;

  /// No description provided for @noteSaved.
  ///
  /// In en, this message translates to:
  /// **'Note saved.'**
  String get noteSaved;

  /// No description provided for @noteDeleted.
  ///
  /// In en, this message translates to:
  /// **'Note deleted.'**
  String get noteDeleted;

  /// No description provided for @deleteNoteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete note'**
  String get deleteNoteTooltip;

  /// No description provided for @deleteNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this note?'**
  String get deleteNoteTitle;

  /// No description provided for @deleteNoteBody.
  ///
  /// In en, this message translates to:
  /// **'The note is removed for everyone in the team. This cannot be undone.'**
  String get deleteNoteBody;

  /// No description provided for @noteNotFound.
  ///
  /// In en, this message translates to:
  /// **'This note no longer exists.'**
  String get noteNotFound;

  /// No description provided for @noteUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated {date}'**
  String noteUpdatedAt(String date);

  /// No description provided for @membersTitle.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get membersTitle;

  /// No description provided for @membersPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'Profiles are private, so other members are shown by their account id.'**
  String get membersPrivacyNote;

  /// No description provided for @memberYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get memberYou;

  /// No description provided for @addMemberButton.
  ///
  /// In en, this message translates to:
  /// **'Add member'**
  String get addMemberButton;

  /// No description provided for @addMemberTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a member'**
  String get addMemberTitle;

  /// No description provided for @addMemberSubmit.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addMemberSubmit;

  /// No description provided for @memberRoleLabel.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get memberRoleLabel;

  /// No description provided for @memberAdded.
  ///
  /// In en, this message translates to:
  /// **'Member added.'**
  String get memberAdded;

  /// No description provided for @removeMemberTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove member'**
  String get removeMemberTooltip;

  /// No description provided for @removeMemberTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this member?'**
  String get removeMemberTitle;

  /// No description provided for @removeMemberBody.
  ///
  /// In en, this message translates to:
  /// **'They lose access to the team\'s notes. The notes they wrote stay.'**
  String get removeMemberBody;

  /// No description provided for @removeMemberConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeMemberConfirm;

  /// No description provided for @memberRemoved.
  ///
  /// In en, this message translates to:
  /// **'Member removed.'**
  String get memberRemoved;

  /// No description provided for @leaveTeamButton.
  ///
  /// In en, this message translates to:
  /// **'Leave team'**
  String get leaveTeamButton;

  /// No description provided for @leaveTeamTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave this team?'**
  String get leaveTeamTitle;

  /// No description provided for @leaveTeamBody.
  ///
  /// In en, this message translates to:
  /// **'You lose access to its notes. The owner can add you again.'**
  String get leaveTeamBody;

  /// No description provided for @leaveTeamConfirm.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leaveTeamConfirm;

  /// No description provided for @teamLeft.
  ///
  /// In en, this message translates to:
  /// **'You left the team.'**
  String get teamLeft;

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountTitle;

  /// No description provided for @accountLoadError.
  ///
  /// In en, this message translates to:
  /// **'Your profile could not be loaded.'**
  String get accountLoadError;

  /// No description provided for @profileSection.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileSection;

  /// No description provided for @privacySection.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get privacySection;

  /// No description provided for @exportDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Export my data'**
  String get exportDataTitle;

  /// No description provided for @exportDataBody.
  ///
  /// In en, this message translates to:
  /// **'Get a copy of your profile, your teams and the notes you wrote.'**
  String get exportDataBody;

  /// No description provided for @exportDataButton.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get exportDataButton;

  /// No description provided for @exportReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get exportReadyTitle;

  /// No description provided for @exportSummary.
  ///
  /// In en, this message translates to:
  /// **'Teams: {teams} · Notes: {notes}'**
  String exportSummary(int teams, int notes);

  /// No description provided for @copyToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyToClipboard;

  /// No description provided for @copiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to the clipboard.'**
  String get copiedToClipboard;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountBody.
  ///
  /// In en, this message translates to:
  /// **'Deletes your profile and the teams only you are in, removes you from other teams and anonymises the notes you wrote.'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountButton.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccountButton;

  /// No description provided for @deleteAccountConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteAccountConfirmTitle;

  /// No description provided for @deleteAccountConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Your account and data are deleted for good. This cannot be undone.'**
  String get deleteAccountConfirmBody;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete for good'**
  String get deleteAccountConfirm;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your account was deleted.'**
  String get accountDeleted;

  /// No description provided for @errorInvalidCredential.
  ///
  /// In en, this message translates to:
  /// **'The email address or password is not right.'**
  String get errorInvalidCredential;

  /// No description provided for @errorEmailAlreadyInUse.
  ///
  /// In en, this message translates to:
  /// **'There is already an account with this email address.'**
  String get errorEmailAlreadyInUse;

  /// No description provided for @errorWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'Choose a stronger password.'**
  String get errorWeakPassword;

  /// No description provided for @errorTooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a moment and try again.'**
  String get errorTooManyRequests;

  /// No description provided for @errorNotAuthenticated.
  ///
  /// In en, this message translates to:
  /// **'Your session has ended. Sign in again.'**
  String get errorNotAuthenticated;

  /// No description provided for @errorRecentSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to confirm it is you.'**
  String get errorRecentSignIn;

  /// No description provided for @errorEmailNotVerifiedYet.
  ///
  /// In en, this message translates to:
  /// **'Your email is not verified yet. Open the link in the email first.'**
  String get errorEmailNotVerifiedYet;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your network and try again.'**
  String get errorNetwork;

  /// No description provided for @errorInvalidInput.
  ///
  /// In en, this message translates to:
  /// **'Some input was not accepted. Check it and try again.'**
  String get errorInvalidInput;

  /// No description provided for @errorOperationKeyReused.
  ///
  /// In en, this message translates to:
  /// **'This action was already sent with other details. Start it again.'**
  String get errorOperationKeyReused;

  /// No description provided for @errorNotTeamOwner.
  ///
  /// In en, this message translates to:
  /// **'Only the team owner can do this.'**
  String get errorNotTeamOwner;

  /// No description provided for @errorRemoveNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'You are not allowed to remove this member.'**
  String get errorRemoveNotAllowed;

  /// No description provided for @errorMemberEmailNotFound.
  ///
  /// In en, this message translates to:
  /// **'There is no account with this email address.'**
  String get errorMemberEmailNotFound;

  /// No description provided for @errorAlreadyMember.
  ///
  /// In en, this message translates to:
  /// **'This person is already a member.'**
  String get errorAlreadyMember;

  /// No description provided for @errorMemberNotVerified.
  ///
  /// In en, this message translates to:
  /// **'This person has not verified their email yet.'**
  String get errorMemberNotVerified;

  /// No description provided for @errorMemberNotFound.
  ///
  /// In en, this message translates to:
  /// **'This person is no longer a member.'**
  String get errorMemberNotFound;

  /// No description provided for @errorCannotRemoveOwner.
  ///
  /// In en, this message translates to:
  /// **'The team owner cannot be removed.'**
  String get errorCannotRemoveOwner;

  /// No description provided for @errorMemberLookupFailed.
  ///
  /// In en, this message translates to:
  /// **'The account could not be looked up. Try again.'**
  String get errorMemberLookupFailed;

  /// No description provided for @errorOwnsTeamWithMembers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You own a team that still has other members. Remove them first, then delete your account.} other{You own {count} teams that still have other members. Remove them first, then delete your account.}}'**
  String errorOwnsTeamWithMembers(int count);

  /// No description provided for @errorAccountDeletionIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Your data was deleted, but removing the sign-in did not finish. Try again to complete it.'**
  String get errorAccountDeletionIncomplete;

  /// No description provided for @errorPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'You do not have access to this.'**
  String get errorPermissionDenied;

  /// No description provided for @errorTeamNotFound.
  ///
  /// In en, this message translates to:
  /// **'This team no longer exists.'**
  String get errorTeamNotFound;

  /// No description provided for @errorTeamDataInvalid.
  ///
  /// In en, this message translates to:
  /// **'This team\'s data is damaged and cannot be changed.'**
  String get errorTeamDataInvalid;

  /// No description provided for @errorTeamNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a team name of at most {max} characters.'**
  String errorTeamNameInvalid(int max);

  /// No description provided for @errorNoteTitleInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a title of at most {max} characters.'**
  String errorNoteTitleInvalid(int max);

  /// No description provided for @errorUnexpected.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errorUnexpected;

  /// No description provided for @routeNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get routeNotFoundTitle;

  /// No description provided for @routeNotFoundBody.
  ///
  /// In en, this message translates to:
  /// **'This page does not exist.'**
  String get routeNotFoundBody;

  /// No description provided for @misconfiguredBuildTitle.
  ///
  /// In en, this message translates to:
  /// **'This build cannot connect'**
  String get misconfiguredBuildTitle;

  /// No description provided for @misconfiguredBuildBody.
  ///
  /// In en, this message translates to:
  /// **'It points at a demo Firebase project, which exists only on the local emulators, but it was built without them. Rebuild it with USE_EMULATOR=true or point it at a real Firebase project.'**
  String get misconfiguredBuildBody;

  /// No description provided for @discardChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardChangesTitle;

  /// No description provided for @discardChangesBody.
  ///
  /// In en, this message translates to:
  /// **'Your changes to this note are not saved yet.'**
  String get discardChangesBody;

  /// No description provided for @discardChangesKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get discardChangesKeepEditing;

  /// No description provided for @discardChangesConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discardChangesConfirm;

  /// No description provided for @noteCreateNotAllowedTitle.
  ///
  /// In en, this message translates to:
  /// **'You can\'t add notes to this team'**
  String get noteCreateNotAllowedTitle;

  /// No description provided for @noteCreateNotAllowedBody.
  ///
  /// In en, this message translates to:
  /// **'You can read this team\'s notes. Ask the owner for editor access to add notes.'**
  String get noteCreateNotAllowedBody;

  /// No description provided for @backToTeam.
  ///
  /// In en, this message translates to:
  /// **'Back to the team'**
  String get backToTeam;

  /// No description provided for @renameTeamTooltip.
  ///
  /// In en, this message translates to:
  /// **'Rename team'**
  String get renameTeamTooltip;

  /// No description provided for @renameTeamTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename team'**
  String get renameTeamTitle;

  /// No description provided for @teamRenamed.
  ///
  /// In en, this message translates to:
  /// **'Team renamed.'**
  String get teamRenamed;

  /// No description provided for @deleteTeamTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete team'**
  String get deleteTeamTooltip;

  /// No description provided for @deleteTeamTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this team?'**
  String get deleteTeamTitle;

  /// No description provided for @deleteTeamBody.
  ///
  /// In en, this message translates to:
  /// **'The team, all its notes and its audit log are deleted for good. This cannot be undone.'**
  String get deleteTeamBody;

  /// No description provided for @deleteTeamConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete team'**
  String get deleteTeamConfirm;

  /// No description provided for @teamDeleted.
  ///
  /// In en, this message translates to:
  /// **'Team deleted.'**
  String get teamDeleted;

  /// No description provided for @deleteTeamBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove the other members first'**
  String get deleteTeamBlockedTitle;

  /// No description provided for @deleteTeamBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'A team can only be deleted when you are its only member. Remove the other members on the members screen, then delete the team.'**
  String get deleteTeamBlockedBody;

  /// No description provided for @deleteTeamBlockedMembersButton.
  ///
  /// In en, this message translates to:
  /// **'Go to members'**
  String get deleteTeamBlockedMembersButton;

  /// No description provided for @errorTeamHasOtherMembers.
  ///
  /// In en, this message translates to:
  /// **'Remove the other members first, then delete the team.'**
  String get errorTeamHasOtherMembers;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'nl'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'nl':
      return AppLocalizationsNl();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
