import 'package:team_notes/domain/exceptions/auth_exceptions.dart';

abstract class AuthRepository {
  Stream<String?> get authIdChanges;

  /// Read at the moment of asking, not from the stream.
  String? get currentUserId;

  String? get currentUserEmail;

  /// As last loaded; [reloadEmailVerified] fetches the latest value.
  bool get isCurrentUserEmailVerified;

  Future<String> signIn({required String email, required String password});

  Future<String> signUp({required String email, required String password});

  Future<void> signOut();

  Future<void> sendEmailVerification();

  /// Reloads the signed-in account and returns whether its email is verified now.
  Future<bool> reloadEmailVerified();

  /// Asks Firebase whether the signed-in account still exists and may sign in; throws [AccountUnavailableException] when it does not.
  /// Does nothing when signed out.
  Future<void> verifyCurrentUser();

  /// Removes the signed-in account itself; only allowed shortly after signing in.
  Future<void> deleteCurrentUser();
}
