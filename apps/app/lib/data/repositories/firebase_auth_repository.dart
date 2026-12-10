import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:team_notes/data/helpers/error_type_log.dart';
import 'package:team_notes/data/helpers/firebase_helper.dart';
import 'package:team_notes/data/services/analytics/error_reporting_service.dart';
import 'package:team_notes/domain/constants/backend_errors.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/repository_interfaces/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? firebaseAuth, ErrorReportingService? errorReporter})
    : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
      _errorReporter = errorReporter ?? ErrorReportingService.noop();

  final FirebaseAuth _firebaseAuth;
  final ErrorReportingService _errorReporter;

  @override
  Stream<String?> get authIdChanges => _firebaseAuth.authStateChanges().map((user) => user?.uid);

  @override
  String? get currentUserId => _firebaseAuth.currentUser?.uid;

  @override
  String? get currentUserEmail => _firebaseAuth.currentUser?.email;

  @override
  bool get isCurrentUserEmailVerified => _firebaseAuth.currentUser?.emailVerified ?? false;

  @override
  Future<String> signIn({required String email, required String password}) async {
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(email: email, password: password);
      final user = credential.user;
      if (user == null) throw UnknownAuthException();
      return user.uid;
    } on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('Error in signIn: ${e.code}\n$stackTrace');
      _errorReporter.maybeReportFirebase(cause: e, stack: stackTrace, operation: 'signIn');
      throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
    } on AuthException {
      rethrow;
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in signIn', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: 'signIn');
      throw UnknownAuthException();
    }
  }

  @override
  Future<String> signUp({required String email, required String password}) async {
    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(email: email, password: password);
      final user = credential.user;
      if (user == null) throw UnknownAuthException();
      return user.uid;
    } on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('Error in signUp: ${e.code}\n$stackTrace');
      _errorReporter.maybeReportFirebase(cause: e, stack: stackTrace, operation: 'signUp');
      throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
    } on AuthException {
      rethrow;
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in signUp', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: 'signUp');
      throw UnknownAuthException();
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _firebaseAuth.signOut();
    } on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('Error in signOut: ${e.code}\n$stackTrace');
      _errorReporter.maybeReportFirebase(cause: e, stack: stackTrace, operation: 'signOut');
      throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
    } on AuthException {
      rethrow;
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in signOut', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: 'signOut');
      throw UnknownAuthException();
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null) throw UserNotAuthenticatedException();
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('Error in sendEmailVerification: ${e.code}\n$stackTrace');
      _errorReporter.maybeReportFirebase(cause: e, stack: stackTrace, operation: 'sendEmailVerification');
      throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
    } on AuthException {
      rethrow;
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in sendEmailVerification', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: 'sendEmailVerification');
      throw UnknownAuthException();
    }
  }

  @override
  Future<bool> reloadEmailVerified() async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null) throw UserNotAuthenticatedException();
      await user.reload();
      final reloaded = _firebaseAuth.currentUser ?? (throw UserNotAuthenticatedException());
      if (!reloaded.emailVerified) return false;
      // A fresh ID token carries email_verified, so the backend sees the change without waiting for the hourly refresh.
      await reloaded.getIdToken(true);
      return true;
    } on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('Error in reloadEmailVerified: ${e.code}\n$stackTrace');
      throw _currentUserException(cause: e, stack: stackTrace, operation: 'reloadEmailVerified');
    } on AuthException {
      rethrow;
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in reloadEmailVerified', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: 'reloadEmailVerified');
      throw UnknownAuthException();
    }
  }

  @override
  Future<void> verifyCurrentUser() async {
    try {
      await _firebaseAuth.currentUser?.reload();
    } on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('Error in verifyCurrentUser: ${e.code}\n$stackTrace');
      throw _currentUserException(cause: e, stack: stackTrace, operation: 'verifyCurrentUser');
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in verifyCurrentUser', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: 'verifyCurrentUser');
      throw UnknownAuthException();
    }
  }

  // For the signed-in account, user-not-found and user-disabled mean the account is gone, not a wrong password.
  Exception _currentUserException({required FirebaseAuthException cause, required StackTrace stack, required String operation}) {
    if (BackendErrors.authAccountUnavailableCodes.contains(cause.code)) {
      final mapped = AccountUnavailableException();
      _errorReporter.maybeReport(mappedError: mapped, cause: cause, stack: stack, operation: operation);
      return mapped;
    }
    _errorReporter.maybeReportFirebase(cause: cause, stack: stack, operation: operation);
    return FirebaseHelper.getExceptionFromErrorCode(code: cause.code, details: null);
  }

  @override
  Future<void> deleteCurrentUser() async {
    try {
      await _firebaseAuth.currentUser?.delete();
    } on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('Error in deleteCurrentUser: ${e.code}\n$stackTrace');
      _errorReporter.maybeReportFirebase(cause: e, stack: stackTrace, operation: 'deleteCurrentUser');
      throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in deleteCurrentUser', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: 'deleteCurrentUser');
      throw UnknownAuthException();
    }
  }
}
