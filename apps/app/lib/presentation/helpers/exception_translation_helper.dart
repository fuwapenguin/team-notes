import 'package:flutter/widgets.dart';
import 'package:team_notes/domain/exceptions/account_exceptions.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';
import 'package:team_notes/domain/exceptions/note_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/note/note.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/localization/localization_context.dart';

/// The one place a domain exception becomes words. Backend codes never reach the screen.
extension ExceptionTranslationHelper on Object {
  String translatedMessage(BuildContext context) {
    final loc = context.loc;
    return switch (this) {
      InvalidCredentialException() => loc.errorInvalidCredential,
      EmailAlreadyInUseException() => loc.errorEmailAlreadyInUse,
      InvalidEmailException() => loc.emailInvalid,
      WeakPasswordException() => loc.errorWeakPassword,
      TooManyRequestsException() => loc.errorTooManyRequests,
      UserNotAuthenticatedException() || AccountUnavailableException() => loc.errorNotAuthenticated,
      RecentSignInRequiredException() => loc.errorRecentSignIn,
      EmailNotVerifiedException() => loc.errorEmailNotVerifiedYet,
      NetworkUnavailableException() => loc.errorNetwork,
      InvalidInputException() => loc.errorInvalidInput,
      OperationKeyReusedException() => loc.errorOperationKeyReused,
      NotTeamOwnerException() => loc.errorNotTeamOwner,
      RemoveMemberNotAllowedException() => loc.errorRemoveNotAllowed,
      MemberEmailNotFoundException() => loc.errorMemberEmailNotFound,
      AlreadyMemberException() => loc.errorAlreadyMember,
      MemberNotVerifiedException() => loc.errorMemberNotVerified,
      MemberNotFoundException() => loc.errorMemberNotFound,
      CannotRemoveOwnerException() => loc.errorCannotRemoveOwner,
      MemberLookupFailedException() => loc.errorMemberLookupFailed,
      OwnsTeamWithMembersException(:final teamIds) => loc.errorOwnsTeamWithMembers(teamIds.isEmpty ? 1 : teamIds.length),
      AccountDeletionIncompleteException() => loc.errorAccountDeletionIncomplete,
      PermissionDeniedException() => loc.errorPermissionDenied,
      TeamNotFoundException() => loc.errorTeamNotFound,
      TeamDataInvalidException() => loc.errorTeamDataInvalid,
      TeamNameInvalidException() => loc.errorTeamNameInvalid(TeamLimits.nameMaxLength),
      TeamHasOtherMembersException() => loc.errorTeamHasOtherMembers,
      NoteTitleInvalidException() => loc.errorNoteTitleInvalid(NoteLimits.titleMaxLength),
      NoteBodyTooLongException() => loc.fieldTooLong(NoteLimits.bodyMaxLength),
      NoteNotFoundException() => loc.noteNotFound,
      _ => loc.errorUnexpected,
    };
  }
}
