import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/repositories/firebase_auth_repository.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_user_repository.dart';
import 'package:team_notes/data/services/analytics/error_reporting_service.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/repository_interfaces/auth_repository.dart';
import 'package:team_notes/domain/repository_interfaces/user_repository.dart';
import 'package:team_notes/domain/user/tn_user.dart';

part 'tn_auth_service.g.dart';

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) {
  return FirebaseAuthRepository(errorReporter: ref.watch(errorReportingServiceProvider));
}

@Riverpod(keepAlive: true)
TnAuthService tnAuthService(Ref ref) {
  return TnAuthService(
    authRepository: ref.watch(authRepositoryProvider),
    userRepository: ref.watch(userRepositoryProvider),
    errorReporter: ref.watch(errorReportingServiceProvider),
  );
}

@Riverpod(keepAlive: true)
Stream<String?> authIdChanges(Ref ref) => ref.watch(authRepositoryProvider).authIdChanges;

@Riverpod(keepAlive: true)
Stream<TnUser?> currentUser(Ref ref) {
  final authRepository = ref.watch(authRepositoryProvider);
  final userRepository = ref.watch(userRepositoryProvider);

  // switchMap by hand: asyncExpand would wait on the first profile stream forever and miss a sign-out.
  final controller = StreamController<TnUser?>();
  StreamSubscription<TnUser?>? userSub;
  final authSub = authRepository.authIdChanges.listen((userId) {
    unawaited(userSub?.cancel());
    userSub = null;
    if (userId == null) {
      controller.add(null);
      return;
    }
    userSub = userRepository.watchUser(userId: userId).listen(controller.add, onError: controller.addError);
  }, onError: controller.addError);

  ref.onDispose(() {
    unawaited(userSub?.cancel());
    unawaited(authSub.cancel());
    unawaited(controller.close());
  });
  return controller.stream;
}

class TnAuthService {
  TnAuthService({required this._authRepository, required this._userRepository, ErrorReportingService? errorReporter})
    : _errorReporter = errorReporter ?? ErrorReportingService.noop();

  final AuthRepository _authRepository;
  final UserRepository _userRepository;
  final ErrorReportingService _errorReporter;

  String? get currentUserId => _authRepository.currentUserId;

  String? get currentUserEmail => _authRepository.currentUserEmail;

  bool get isEmailVerified => _authRepository.isCurrentUserEmailVerified;

  String requireUserId() => currentUserId ?? (throw UserNotAuthenticatedException());

  Future<void> signIn({required String email, required String password}) async {
    await _authRepository.signIn(email: email.trim(), password: password);
  }

  /// Creates the sign-in, then the profile, then sends the verification email. Without a profile the new sign-in is removed again, so the
  /// email is free to retry.
  Future<void> signUp({required String displayName, required String email, required String password}) async {
    final trimmedEmail = email.trim();
    final userId = await _authRepository.signUp(email: trimmedEmail, password: password);
    try {
      // The rules compare with the sign-in's own email, which Firebase stores in lowercase.
      final profileEmail = _authRepository.currentUserEmail ?? trimmedEmail.toLowerCase();
      await _userRepository.createUser(userId: userId, displayName: displayName.trim(), email: profileEmail);
    } catch (e, stackTrace) {
      debugPrint('Error in signUp: $e\n$stackTrace');
      await _rollBackSignUp();
      rethrow;
    }
    await _sendFirstVerificationEmail();
  }

  // The account is complete without it and the verify screen offers a resend, so a failed send must not fail the sign-up.
  Future<void> _sendFirstVerificationEmail() async {
    try {
      await _authRepository.sendEmailVerification();
    } catch (e, stackTrace) {
      debugPrint('Error in _sendFirstVerificationEmail: $e\n$stackTrace');
      _errorReporter.maybeReport(mappedError: e, cause: e, stack: stackTrace, operation: 'signUp.sendEmailVerification');
    }
  }

  Future<void> sendEmailVerification() async {
    await _authRepository.sendEmailVerification();
  }

  /// Throws [EmailNotVerifiedException] while the link has not been opened, and signs out when the account itself is gone.
  Future<void> confirmEmailVerified() async {
    final checkedUserId = currentUserId;
    final bool verified;
    try {
      verified = await _authRepository.reloadEmailVerified();
    } on AccountUnavailableException catch (e) {
      debugPrint('confirmEmailVerified: account unavailable: $e');
      await _signOutUnavailableAccount(checkedUserId: checkedUserId);
      rethrow;
    }
    if (!verified) throw EmailNotVerifiedException();
  }

  /// Signs out when Firebase says the signed-in account was deleted, disabled or revoked. An offline or unknown failure keeps the session,
  /// so this never throws.
  Future<void> signOutIfAccountUnavailable() async {
    final checkedUserId = currentUserId;
    try {
      await _authRepository.verifyCurrentUser();
    } on AccountUnavailableException catch (e) {
      debugPrint('signOutIfAccountUnavailable: account unavailable: $e');
      await _signOutUnavailableAccount(checkedUserId: checkedUserId);
    } catch (e, stackTrace) {
      debugPrint('Error in signOutIfAccountUnavailable: $e\n$stackTrace');
    }
  }

  Future<void> _signOutUnavailableAccount({required String? checkedUserId}) async {
    // A slow check must not sign out someone who signed in as another account meanwhile.
    if (checkedUserId == null || currentUserId != checkedUserId) return;
    try {
      await _authRepository.signOut();
    } catch (e, stackTrace) {
      debugPrint('Error in _signOutUnavailableAccount: $e\n$stackTrace');
      _errorReporter.report(error: e, stack: stackTrace, operation: 'signOutUnavailableAccount');
    }
  }

  Future<void> _rollBackSignUp() async {
    try {
      await _authRepository.deleteCurrentUser();
      return;
    } catch (e, stackTrace) {
      debugPrint('Error in _rollBackSignUp delete: $e\n$stackTrace');
      _errorReporter.report(error: e, stack: stackTrace, operation: 'signUp.rollBack');
    }
    try {
      await _authRepository.signOut();
    } catch (e, stackTrace) {
      debugPrint('Error in _rollBackSignUp sign-out: $e\n$stackTrace');
      _errorReporter.report(error: e, stack: stackTrace, operation: 'signUp.signOut');
    }
  }

  Future<void> signOut() => _authRepository.signOut();
}
