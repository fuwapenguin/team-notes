abstract class AuthException implements Exception {}

// One type for a wrong password, an unknown address and a disabled account, so the form never confirms an account exists.
class InvalidCredentialException extends AuthException {}

class EmailAlreadyInUseException extends AuthException {}

class InvalidEmailException extends AuthException {}

class WeakPasswordException extends AuthException {}

class TooManyRequestsException extends AuthException {}

class UserNotAuthenticatedException extends AuthException {}

class RecentSignInRequiredException extends AuthException {}

// The signed-in account has not opened its verification link yet.
class EmailNotVerifiedException extends AuthException {}

// Firebase no longer accepts the signed-in account: deleted, disabled or its session revoked elsewhere.
class AccountUnavailableException extends AuthException {}

class UnknownAuthException extends AuthException {}
