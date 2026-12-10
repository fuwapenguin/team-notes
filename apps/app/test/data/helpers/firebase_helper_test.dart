import 'package:flutter_test/flutter_test.dart';
import 'package:team_notes/data/helpers/firebase_helper.dart';
import 'package:team_notes/domain/constants/backend_errors.dart';
import 'package:team_notes/domain/exceptions/account_exceptions.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';

void main() {
  group('FirebaseHelper.getExceptionFromErrorCode', () {
    final backendCodes = <String, Type>{
      BackendErrors.unauthenticated: UserNotAuthenticatedException,
      BackendErrors.validationError: InvalidInputException,
      BackendErrors.notTeamOwner: NotTeamOwnerException,
      BackendErrors.removeNotAllowed: RemoveMemberNotAllowedException,
      BackendErrors.userNotFound: MemberEmailNotFoundException,
      BackendErrors.alreadyMember: AlreadyMemberException,
      BackendErrors.userNotVerified: MemberNotVerifiedException,
      BackendErrors.memberNotFound: MemberNotFoundException,
      BackendErrors.cannotRemoveOwner: CannotRemoveOwnerException,
      BackendErrors.ownsTeamWithMembers: OwnsTeamWithMembersException,
      BackendErrors.idempotencyKeyReused: OperationKeyReusedException,
      BackendErrors.teamDataInvalid: TeamDataInvalidException,
      BackendErrors.authLookupFailed: MemberLookupFailedException,
      BackendErrors.accountDeletionIncomplete: AccountDeletionIncompleteException,
    };

    for (final entry in backendCodes.entries) {
      test('maps details.code ${entry.key} to ${entry.value}', () {
        final exception = FirebaseHelper.getExceptionFromErrorCode(code: 'failed-precondition', details: {BackendErrors.detailsCode: entry.key});
        expect(exception.runtimeType, entry.value);
      });
    }

    final firebaseCodes = <String, Type>{
      BackendErrors.firebaseUnauthenticated: UserNotAuthenticatedException,
      BackendErrors.firebasePermissionDenied: PermissionDeniedException,
      BackendErrors.firebaseNotFound: TeamNotFoundException,
      BackendErrors.firebaseUnavailable: NetworkUnavailableException,
      BackendErrors.firebaseDeadlineExceeded: NetworkUnavailableException,
      BackendErrors.firebaseInvalidArgument: InvalidInputException,
      BackendErrors.authInvalidCredential: InvalidCredentialException,
      BackendErrors.authWrongPassword: InvalidCredentialException,
      BackendErrors.authUserNotFound: InvalidCredentialException,
      BackendErrors.authUserDisabled: InvalidCredentialException,
      BackendErrors.authEmailAlreadyInUse: EmailAlreadyInUseException,
      BackendErrors.authInvalidEmail: InvalidEmailException,
      BackendErrors.authWeakPassword: WeakPasswordException,
      BackendErrors.authTooManyRequests: TooManyRequestsException,
      BackendErrors.authNetworkRequestFailed: NetworkUnavailableException,
      BackendErrors.authRequiresRecentLogin: RecentSignInRequiredException,
    };

    for (final entry in firebaseCodes.entries) {
      test('maps code ${entry.key} to ${entry.value}', () {
        expect(FirebaseHelper.getExceptionFromErrorCode(code: entry.key, details: null).runtimeType, entry.value);
      });
    }

    test('prefers the TN code in details over the gRPC code', () {
      final exception = FirebaseHelper.getExceptionFromErrorCode(
        code: BackendErrors.firebasePermissionDenied,
        details: {BackendErrors.detailsCode: BackendErrors.notTeamOwner},
      );
      expect(exception, isA<NotTeamOwnerException>());
    });

    test('falls back to the code when details carry no code', () {
      final exception = FirebaseHelper.getExceptionFromErrorCode(code: BackendErrors.firebasePermissionDenied, details: {'issues': <Object>[]});
      expect(exception, isA<PermissionDeniedException>());
    });

    test('carries the team ids of TN_OWNS_TEAM_WITH_MEMBERS, keeping only strings', () {
      final exception = FirebaseHelper.getExceptionFromErrorCode(
        code: 'failed-precondition',
        details: {
          BackendErrors.detailsCode: BackendErrors.ownsTeamWithMembers,
          BackendErrors.detailsTeamIds: ['team-a', 7, 'team-b'],
        },
      );
      expect(exception, isA<OwnsTeamWithMembersException>().having((e) => e.teamIds, 'teamIds', ['team-a', 'team-b']));
    });

    test('gives an empty team list when the backend sends none', () {
      final exception = FirebaseHelper.getExceptionFromErrorCode(
        code: 'failed-precondition',
        details: {BackendErrors.detailsCode: BackendErrors.ownsTeamWithMembers},
      );
      expect(exception, isA<OwnsTeamWithMembersException>().having((e) => e.teamIds, 'teamIds', isEmpty));
    });

    test('maps an unknown code to UnexpectedException', () {
      expect(FirebaseHelper.getExceptionFromErrorCode(code: 'internal', details: {BackendErrors.detailsCode: 'TN_SOMETHING_NEW'}), isA<UnexpectedException>());
    });
  });
}
