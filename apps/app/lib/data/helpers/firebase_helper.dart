import 'package:team_notes/domain/constants/backend_errors.dart';
import 'package:team_notes/domain/exceptions/account_exceptions.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';

class FirebaseHelper {
  /// Maps a Firebase code, or the more specific `details.code` a callable sends, to a domain exception.
  static Exception getExceptionFromErrorCode({required String code, required Object? details}) {
    final detailsMap = details is Map ? details : null;
    final effectiveCode = detailsMap?[BackendErrors.detailsCode]?.toString() ?? code;

    switch (effectiveCode) {
      case BackendErrors.unauthenticated:
      case BackendErrors.firebaseUnauthenticated:
        return UserNotAuthenticatedException();
      case BackendErrors.validationError:
      case BackendErrors.firebaseInvalidArgument:
        return InvalidInputException();
      case BackendErrors.notTeamOwner:
        return NotTeamOwnerException();
      case BackendErrors.removeNotAllowed:
        return RemoveMemberNotAllowedException();
      case BackendErrors.userNotFound:
        return MemberEmailNotFoundException();
      case BackendErrors.alreadyMember:
        return AlreadyMemberException();
      case BackendErrors.userNotVerified:
        return MemberNotVerifiedException();
      case BackendErrors.memberNotFound:
        return MemberNotFoundException();
      case BackendErrors.cannotRemoveOwner:
        return CannotRemoveOwnerException();
      case BackendErrors.ownsTeamWithMembers:
        return OwnsTeamWithMembersException(teamIds: _teamIds(details: detailsMap));
      case BackendErrors.idempotencyKeyReused:
        return OperationKeyReusedException();
      case BackendErrors.teamDataInvalid:
        return TeamDataInvalidException();
      case BackendErrors.authLookupFailed:
        return MemberLookupFailedException();
      case BackendErrors.accountDeletionIncomplete:
        return AccountDeletionIncompleteException();
      case BackendErrors.firebasePermissionDenied:
        return PermissionDeniedException();
      case BackendErrors.firebaseNotFound:
        return TeamNotFoundException();
      case BackendErrors.firebaseUnavailable:
      case BackendErrors.firebaseDeadlineExceeded:
      case BackendErrors.authNetworkRequestFailed:
        return NetworkUnavailableException();
      case BackendErrors.authInvalidCredential:
      case BackendErrors.authWrongPassword:
      case BackendErrors.authUserNotFound:
      case BackendErrors.authUserDisabled:
        return InvalidCredentialException();
      case BackendErrors.authEmailAlreadyInUse:
        return EmailAlreadyInUseException();
      case BackendErrors.authInvalidEmail:
        return InvalidEmailException();
      case BackendErrors.authWeakPassword:
        return WeakPasswordException();
      case BackendErrors.authTooManyRequests:
        return TooManyRequestsException();
      case BackendErrors.authRequiresRecentLogin:
        return RecentSignInRequiredException();
      default:
        return UnexpectedException();
    }
  }

  static List<String> _teamIds({required Map<dynamic, dynamic>? details}) {
    final raw = details?[BackendErrors.detailsTeamIds];
    return raw is List ? raw.whereType<String>().toList() : const [];
  }
}
