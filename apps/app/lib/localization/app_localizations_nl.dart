// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Dutch Flemish (`nl`).
class AppLocalizationsNl extends AppLocalizations {
  AppLocalizationsNl([String locale = 'nl']) : super(locale);

  @override
  String get appTitle => 'Team Notes';

  @override
  String get retry => 'Opnieuw proberen';

  @override
  String get cancel => 'Annuleren';

  @override
  String get save => 'Opslaan';

  @override
  String get delete => 'Verwijderen';

  @override
  String get close => 'Sluiten';

  @override
  String get stateErrorTitle => 'Er ging iets mis';

  @override
  String get fieldRequired => 'Dit veld is verplicht.';

  @override
  String fieldTooLong(int max) {
    return 'Gebruik maximaal $max tekens.';
  }

  @override
  String get showPassword => 'Wachtwoord tonen';

  @override
  String get hidePassword => 'Wachtwoord verbergen';

  @override
  String get emailLabel => 'E-mail';

  @override
  String get passwordLabel => 'Wachtwoord';

  @override
  String get confirmPasswordLabel => 'Herhaal wachtwoord';

  @override
  String get displayNameLabel => 'Je naam';

  @override
  String get emailInvalid => 'Vul een geldig e-mailadres in.';

  @override
  String passwordTooShort(int min) {
    return 'Gebruik minstens $min tekens.';
  }

  @override
  String get passwordsDoNotMatch => 'De wachtwoorden komen niet overeen.';

  @override
  String get signInTitle => 'Inloggen';

  @override
  String get signInButton => 'Inloggen';

  @override
  String get signInNoAccount => 'Nog geen account? Maak er een aan';

  @override
  String get signUpTitle => 'Account aanmaken';

  @override
  String get signUpButton => 'Account aanmaken';

  @override
  String get signUpHaveAccount => 'Heb je al een account? Log in';

  @override
  String get signOut => 'Uitloggen';

  @override
  String get verifyEmailTitle => 'Bevestig je e-mailadres';

  @override
  String verifyEmailBody(String email) {
    return 'Open de bevestigingslink die we naar $email hebben gestuurd. Zodra je e-mailadres is bevestigd, kun je Team Notes gebruiken en kunnen teams je toevoegen.';
  }

  @override
  String get verifyEmailBodyNoAddress =>
      'Open de bevestigingslink die we je hebben gestuurd. Zodra je e-mailadres is bevestigd, kun je Team Notes gebruiken en kunnen teams je toevoegen.';

  @override
  String get verifyEmailSpamHint => 'Geen e-mail ontvangen? Kijk in je spammap of stuur een nieuwe link.';

  @override
  String get verifyEmailConfirmButton => 'Ik heb mijn e-mailadres bevestigd';

  @override
  String get verifyEmailResendButton => 'Stuur een nieuwe link';

  @override
  String verifyEmailResendCooldown(int seconds) {
    return 'Nieuwe link over $seconds s';
  }

  @override
  String get verifyEmailSent => 'Er is een nieuwe link onderweg.';

  @override
  String get verifyEmailAccountButton => 'Account en gegevens';

  @override
  String get teamsTitle => 'Je teams';

  @override
  String get teamsEmptyTitle => 'Nog geen teams';

  @override
  String get teamsEmptyBody => 'Maak een team aan om notities te delen.';

  @override
  String get teamsLoadError => 'Je teams konden niet worden geladen.';

  @override
  String get createTeamButton => 'Nieuw team';

  @override
  String get createTeamTitle => 'Nieuw team';

  @override
  String get teamNameLabel => 'Teamnaam';

  @override
  String get createTeamSubmit => 'Aanmaken';

  @override
  String get teamCreated => 'Team aangemaakt.';

  @override
  String get teamRoleOwner => 'Eigenaar';

  @override
  String get teamRoleEditor => 'Bewerker';

  @override
  String get teamRoleViewer => 'Lezer';

  @override
  String teamMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count leden',
      one: '1 lid',
    );
    return '$_temp0';
  }

  @override
  String get teamLoadError => 'Dit team kon niet worden geladen.';

  @override
  String get teamGoneTitle => 'Team niet beschikbaar';

  @override
  String get teamGoneBody => 'Dit team bestaat niet meer, of je bent geen lid meer.';

  @override
  String get backToTeams => 'Terug naar je teams';

  @override
  String get notesEmptyTitle => 'Nog geen notities';

  @override
  String get notesEmptyBodyWriter => 'Voeg de eerste notitie voor je team toe.';

  @override
  String get notesEmptyBodyViewer => 'Notities van je team verschijnen hier.';

  @override
  String get notesLoadError => 'De notities konden niet worden geladen.';

  @override
  String get newNoteButton => 'Nieuwe notitie';

  @override
  String get membersTooltip => 'Leden';

  @override
  String get accountTooltip => 'Account';

  @override
  String get viewerReadOnlyNotice => 'Je kunt deze notities lezen. Vraag de eigenaar om bewerkrechten om te schrijven.';

  @override
  String get noteEditorNewTitle => 'Nieuwe notitie';

  @override
  String get noteEditorEditTitle => 'Notitie bewerken';

  @override
  String get noteEditorReadTitle => 'Notitie';

  @override
  String get noteTitleLabel => 'Titel';

  @override
  String get noteBodyLabel => 'Notitie';

  @override
  String get noteSaved => 'Notitie opgeslagen.';

  @override
  String get noteDeleted => 'Notitie verwijderd.';

  @override
  String get deleteNoteTooltip => 'Notitie verwijderen';

  @override
  String get deleteNoteTitle => 'Deze notitie verwijderen?';

  @override
  String get deleteNoteBody => 'De notitie verdwijnt voor iedereen in het team. Dit kan niet ongedaan worden gemaakt.';

  @override
  String get noteNotFound => 'Deze notitie bestaat niet meer.';

  @override
  String noteUpdatedAt(String date) {
    return 'Bijgewerkt $date';
  }

  @override
  String get membersTitle => 'Leden';

  @override
  String get membersPrivacyNote => 'Profielen zijn privé, daarom zie je andere leden aan hun account-id.';

  @override
  String get memberYou => 'Jij';

  @override
  String get addMemberButton => 'Lid toevoegen';

  @override
  String get addMemberTitle => 'Een lid toevoegen';

  @override
  String get addMemberSubmit => 'Toevoegen';

  @override
  String get memberRoleLabel => 'Rol';

  @override
  String get memberAdded => 'Lid toegevoegd.';

  @override
  String get removeMemberTooltip => 'Lid verwijderen';

  @override
  String get removeMemberTitle => 'Dit lid verwijderen?';

  @override
  String get removeMemberBody => 'Diegene verliest toegang tot de notities van het team. Geschreven notities blijven staan.';

  @override
  String get removeMemberConfirm => 'Verwijderen';

  @override
  String get memberRemoved => 'Lid verwijderd.';

  @override
  String get leaveTeamButton => 'Team verlaten';

  @override
  String get leaveTeamTitle => 'Dit team verlaten?';

  @override
  String get leaveTeamBody => 'Je verliest toegang tot de notities. De eigenaar kan je opnieuw toevoegen.';

  @override
  String get leaveTeamConfirm => 'Verlaten';

  @override
  String get teamLeft => 'Je hebt het team verlaten.';

  @override
  String get accountTitle => 'Account';

  @override
  String get accountLoadError => 'Je profiel kon niet worden geladen.';

  @override
  String get profileSection => 'Profiel';

  @override
  String get privacySection => 'Je gegevens';

  @override
  String get exportDataTitle => 'Mijn gegevens exporteren';

  @override
  String get exportDataBody => 'Ontvang een kopie van je profiel, je teams en de notities die je schreef.';

  @override
  String get exportDataButton => 'Exporteren';

  @override
  String get exportReadyTitle => 'Je gegevens';

  @override
  String exportSummary(int teams, int notes) {
    return 'Teams: $teams · Notities: $notes';
  }

  @override
  String get copyToClipboard => 'Kopiëren';

  @override
  String get copiedToClipboard => 'Gekopieerd naar het klembord.';

  @override
  String get deleteAccountTitle => 'Mijn account verwijderen';

  @override
  String get deleteAccountBody =>
      'Verwijdert je profiel en de teams waarin alleen jij zit, haalt je uit andere teams en anonimiseert de notities die je schreef.';

  @override
  String get deleteAccountButton => 'Account verwijderen';

  @override
  String get deleteAccountConfirmTitle => 'Je account verwijderen?';

  @override
  String get deleteAccountConfirmBody => 'Je account en gegevens worden definitief verwijderd. Dit kan niet ongedaan worden gemaakt.';

  @override
  String get deleteAccountConfirm => 'Definitief verwijderen';

  @override
  String get accountDeleted => 'Je account is verwijderd.';

  @override
  String get errorInvalidCredential => 'Het e-mailadres of wachtwoord klopt niet.';

  @override
  String get errorEmailAlreadyInUse => 'Er bestaat al een account met dit e-mailadres.';

  @override
  String get errorWeakPassword => 'Kies een sterker wachtwoord.';

  @override
  String get errorTooManyRequests => 'Te veel pogingen. Wacht even en probeer het opnieuw.';

  @override
  String get errorNotAuthenticated => 'Je sessie is verlopen. Log opnieuw in.';

  @override
  String get errorRecentSignIn => 'Log opnieuw in om te bevestigen dat jij het bent.';

  @override
  String get errorEmailNotVerifiedYet => 'Je e-mailadres is nog niet bevestigd. Open eerst de link in de e-mail.';

  @override
  String get errorNetwork => 'Geen verbinding. Controleer je netwerk en probeer het opnieuw.';

  @override
  String get errorInvalidInput => 'Een deel van de invoer werd niet geaccepteerd. Controleer het en probeer het opnieuw.';

  @override
  String get errorOperationKeyReused => 'Deze actie is al met andere gegevens verstuurd. Begin opnieuw.';

  @override
  String get errorNotTeamOwner => 'Alleen de eigenaar van het team kan dit doen.';

  @override
  String get errorRemoveNotAllowed => 'Je mag dit lid niet verwijderen.';

  @override
  String get errorMemberEmailNotFound => 'Er is geen account met dit e-mailadres.';

  @override
  String get errorAlreadyMember => 'Deze persoon is al lid.';

  @override
  String get errorMemberNotVerified => 'Deze persoon heeft het e-mailadres nog niet bevestigd.';

  @override
  String get errorMemberNotFound => 'Deze persoon is geen lid meer.';

  @override
  String get errorCannotRemoveOwner => 'De eigenaar van het team kan niet worden verwijderd.';

  @override
  String get errorMemberLookupFailed => 'Het account kon niet worden opgezocht. Probeer het opnieuw.';

  @override
  String errorOwnsTeamWithMembers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Je bent eigenaar van $count teams met andere leden. Verwijder die eerst en verwijder daarna je account.',
      one: 'Je bent eigenaar van een team met andere leden. Verwijder die eerst en verwijder daarna je account.',
    );
    return '$_temp0';
  }

  @override
  String get errorAccountDeletionIncomplete =>
      'Je gegevens zijn verwijderd, maar het verwijderen van je inlog is niet afgerond. Probeer het opnieuw om het af te ronden.';

  @override
  String get errorPermissionDenied => 'Je hebt hier geen toegang toe.';

  @override
  String get errorTeamNotFound => 'Dit team bestaat niet meer.';

  @override
  String get errorTeamDataInvalid => 'De gegevens van dit team zijn beschadigd en kunnen niet worden gewijzigd.';

  @override
  String errorTeamNameInvalid(int max) {
    return 'Vul een teamnaam van maximaal $max tekens in.';
  }

  @override
  String errorNoteTitleInvalid(int max) {
    return 'Vul een titel van maximaal $max tekens in.';
  }

  @override
  String get errorUnexpected => 'Er ging iets mis. Probeer het opnieuw.';

  @override
  String get routeNotFoundTitle => 'Pagina niet gevonden';

  @override
  String get routeNotFoundBody => 'Deze pagina bestaat niet.';

  @override
  String get misconfiguredBuildTitle => 'Deze build kan geen verbinding maken';

  @override
  String get misconfiguredBuildBody =>
      'Hij gebruikt een demo-Firebase-project, dat alleen op de lokale emulators bestaat, maar is zonder die emulators gebouwd. Bouw hem opnieuw met USE_EMULATOR=true of koppel hem aan een echt Firebase-project.';

  @override
  String get discardChangesTitle => 'Wijzigingen weggooien?';

  @override
  String get discardChangesBody => 'Je wijzigingen aan deze notitie zijn nog niet opgeslagen.';

  @override
  String get discardChangesKeepEditing => 'Verder bewerken';

  @override
  String get discardChangesConfirm => 'Weggooien';

  @override
  String get noteCreateNotAllowedTitle => 'Je kunt geen notities aan dit team toevoegen';

  @override
  String get noteCreateNotAllowedBody => 'Je kunt de notities van dit team lezen. Vraag de eigenaar om bewerkrechten als je notities wilt toevoegen.';

  @override
  String get backToTeam => 'Terug naar het team';

  @override
  String get renameTeamTooltip => 'Team hernoemen';

  @override
  String get renameTeamTitle => 'Team hernoemen';

  @override
  String get teamRenamed => 'Team hernoemd.';

  @override
  String get deleteTeamTooltip => 'Team verwijderen';

  @override
  String get deleteTeamTitle => 'Dit team verwijderen?';

  @override
  String get deleteTeamBody => 'Het team, alle notities erin en het auditlog worden definitief verwijderd. Dit kan niet ongedaan worden gemaakt.';

  @override
  String get deleteTeamConfirm => 'Team verwijderen';

  @override
  String get teamDeleted => 'Team verwijderd.';

  @override
  String get deleteTeamBlockedTitle => 'Verwijder eerst de andere leden';

  @override
  String get deleteTeamBlockedBody =>
      'Een team kan alleen worden verwijderd als jij het enige lid bent. Verwijder de andere leden in het ledenscherm en verwijder daarna het team.';

  @override
  String get deleteTeamBlockedMembersButton => 'Naar leden';

  @override
  String get errorTeamHasOtherMembers => 'Verwijder eerst de andere leden en verwijder daarna het team.';
}
