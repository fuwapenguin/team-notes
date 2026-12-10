import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/data/helpers/firebase_helper.dart';
import 'package:team_notes/domain/constants/backend_errors.dart';
import 'package:team_notes/domain/exceptions/account_exceptions.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';
import 'package:team_notes/domain/exceptions/note_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/note/note.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/localization/app_localizations.dart';
import 'package:team_notes/presentation/helpers/exception_translation_helper.dart';

import '../../helpers/test_app.dart';

void main() {
  Future<String Function(Object)> translatorFor({required WidgetTester tester, required Locale locale}) async {
    late BuildContext captured;
    await pumpTestApp(
      tester: tester,
      locale: locale,
      child: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox();
        },
      ),
    );
    return (Object error) => error.translatedMessage(captured);
  }

  const tnCodes = [
    BackendErrors.unauthenticated,
    BackendErrors.validationError,
    BackendErrors.notTeamOwner,
    BackendErrors.removeNotAllowed,
    BackendErrors.userNotFound,
    BackendErrors.alreadyMember,
    BackendErrors.userNotVerified,
    BackendErrors.memberNotFound,
    BackendErrors.cannotRemoveOwner,
    BackendErrors.ownsTeamWithMembers,
    BackendErrors.idempotencyKeyReused,
    BackendErrors.teamDataInvalid,
    BackendErrors.authLookupFailed,
    BackendErrors.accountDeletionIncomplete,
  ];

  for (final locale in [en, nl]) {
    testWidgets('every TN code reaches the screen as its own ${locale.languageCode} message, never the code', (tester) async {
      final translate = await translatorFor(tester: tester, locale: locale);
      final loc = lookupAppLocalizations(locale);
      final messages = <String>{};
      for (final code in tnCodes) {
        final message = translate(FirebaseHelper.getExceptionFromErrorCode(code: 'failed-precondition', details: {BackendErrors.detailsCode: code}));
        expect(message, isNot(loc.errorUnexpected), reason: code);
        expect(message, isNot(contains('TN_')), reason: code);
        messages.add(message);
      }
      expect(messages, hasLength(tnCodes.length));
    });
  }

  testWidgets('maps each domain exception to its English text', (tester) async {
    final translate = await translatorFor(tester: tester, locale: en);
    final loc = lookupAppLocalizations(en);
    final expected = <Object, String>{
      InvalidCredentialException(): loc.errorInvalidCredential,
      EmailAlreadyInUseException(): loc.errorEmailAlreadyInUse,
      InvalidEmailException(): loc.emailInvalid,
      WeakPasswordException(): loc.errorWeakPassword,
      TooManyRequestsException(): loc.errorTooManyRequests,
      RecentSignInRequiredException(): loc.errorRecentSignIn,
      EmailNotVerifiedException(): loc.errorEmailNotVerifiedYet,
      MemberNotVerifiedException(): loc.errorMemberNotVerified,
      NetworkUnavailableException(): loc.errorNetwork,
      PermissionDeniedException(): loc.errorPermissionDenied,
      TeamNotFoundException(): loc.errorTeamNotFound,
      TeamNameInvalidException(): loc.errorTeamNameInvalid(TeamLimits.nameMaxLength),
      TeamHasOtherMembersException(): loc.errorTeamHasOtherMembers,
      NoteTitleInvalidException(): loc.errorNoteTitleInvalid(NoteLimits.titleMaxLength),
      NoteBodyTooLongException(): loc.fieldTooLong(NoteLimits.bodyMaxLength),
      NoteNotFoundException(): loc.noteNotFound,
      UnknownAuthException(): loc.errorUnexpected,
      StateError('raw'): loc.errorUnexpected,
    };
    for (final entry in expected.entries) {
      expect(translate(entry.key), entry.value, reason: entry.key.runtimeType.toString());
    }
  });

  testWidgets('the owns-team message counts the teams in Dutch and English', (tester) async {
    var translate = await translatorFor(tester: tester, locale: nl);
    expect(translate(OwnsTeamWithMembersException(teamIds: const ['a', 'b'])), contains('2 teams'));
    expect(translate(OwnsTeamWithMembersException(teamIds: const [])), lookupAppLocalizations(nl).errorOwnsTeamWithMembers(1));

    translate = await translatorFor(tester: tester, locale: en);
    expect(translate(OwnsTeamWithMembersException(teamIds: const ['a', 'b', 'c'])), startsWith('You own 3 teams'));
    expect(translate(AccountDeletionIncompleteException()), lookupAppLocalizations(en).errorAccountDeletionIncomplete);
  });
}
