class BackendErrors {
  // Team Notes callable codes, sent in `HttpsError.details.code`. Mirrors apps/backend/functions/src/constants/tn_error_codes.ts.
  static const String unauthenticated = 'TN_UNAUTHENTICATED';
  static const String validationError = 'TN_VALIDATION_ERROR';
  static const String notTeamOwner = 'TN_NOT_TEAM_OWNER';
  static const String removeNotAllowed = 'TN_REMOVE_NOT_ALLOWED';
  static const String userNotFound = 'TN_USER_NOT_FOUND';
  static const String alreadyMember = 'TN_ALREADY_MEMBER';
  static const String userNotVerified = 'TN_USER_NOT_VERIFIED';
  static const String memberNotFound = 'TN_MEMBER_NOT_FOUND';
  static const String cannotRemoveOwner = 'TN_CANNOT_REMOVE_OWNER';
  static const String ownsTeamWithMembers = 'TN_OWNS_TEAM_WITH_MEMBERS';
  static const String idempotencyKeyReused = 'TN_IDEMPOTENCY_KEY_REUSED';
  static const String teamDataInvalid = 'TN_TEAM_DATA_INVALID';
  static const String authLookupFailed = 'TN_AUTH_LOOKUP_FAILED';
  static const String accountDeletionIncomplete = 'TN_ACCOUNT_DELETION_INCOMPLETE';

  // Firebase status codes (Firestore, Functions).
  static const String firebaseUnauthenticated = 'unauthenticated';
  static const String firebasePermissionDenied = 'permission-denied';
  static const String firebaseNotFound = 'not-found';
  static const String firebaseUnavailable = 'unavailable';
  static const String firebaseDeadlineExceeded = 'deadline-exceeded';
  static const String firebaseInvalidArgument = 'invalid-argument';

  // Firebase Auth codes.
  static const String authInvalidCredential = 'invalid-credential';
  static const String authWrongPassword = 'wrong-password';
  static const String authUserNotFound = 'user-not-found';
  static const String authUserDisabled = 'user-disabled';
  static const String authEmailAlreadyInUse = 'email-already-in-use';
  static const String authInvalidEmail = 'invalid-email';
  static const String authWeakPassword = 'weak-password';
  static const String authTooManyRequests = 'too-many-requests';
  static const String authNetworkRequestFailed = 'network-request-failed';
  static const String authRequiresRecentLogin = 'requires-recent-login';
  static const String authUserTokenExpired = 'user-token-expired';
  static const String authInvalidUserToken = 'invalid-user-token';

  // A check of the signed-in account answered with one of these: it was deleted, disabled or its session revoked.
  static const Set<String> authAccountUnavailableCodes = {
    authUserNotFound,
    authUserDisabled,
    authUserTokenExpired,
    authInvalidUserToken,
  };

  // Keys inside `details`.
  static const String detailsCode = 'code';
  static const String detailsTeamIds = 'teamIds';
}
