import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/exceptions/note_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';

/// A refusal or a missing document does not heal, so retrying would only re-send a listener the rules denied.
Duration? tnProviderRetry(int retryCount, Object error) {
  if (error is PermissionDeniedException ||
      error is TeamNotFoundException ||
      error is NoteNotFoundException ||
      error is UserNotAuthenticatedException ||
      error is TeamDataInvalidException) {
    return null;
  }
  return ProviderContainer.defaultRetry(retryCount, error);
}
