import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/firebase/firebase_firestore_provider.dart';
import 'package:team_notes/data/helpers/error_type_log.dart';
import 'package:team_notes/data/helpers/firebase_helper.dart';
import 'package:team_notes/data/services/analytics/error_reporting_service.dart';
import 'package:team_notes/domain/constants/database_constants.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/repository_interfaces/user_repository.dart';
import 'package:team_notes/domain/user/tn_user.dart';

part 'firebase_firestore_user_repository.g.dart';

class FirebaseFirestoreUserRepository implements UserRepository {
  FirebaseFirestoreUserRepository({required this._firestore, ErrorReportingService? errorReporter})
    : _errorReporter = errorReporter ?? ErrorReportingService.noop();

  final FirebaseFirestore _firestore;
  final ErrorReportingService _errorReporter;

  @override
  Stream<TnUser?> watchUser({required String userId}) {
    return _firestore
        .collection(DatabaseConstants.usersCollection)
        .doc(userId)
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();
          if (data == null) return null;
          return TnUser.fromJson({...data, 'id': snapshot.id});
        })
        .transform(
          StreamTransformer<TnUser?, TnUser?>.fromHandlers(
            handleError: (error, stackTrace, sink) {
              debugPrintErrorType(label: 'Error in watchUser', error: error, stackTrace: stackTrace);
              if (error is FirebaseException) {
                _errorReporter.maybeReportFirebase(cause: error, stack: stackTrace, operation: 'watchUser');
                sink.addError(FirebaseHelper.getExceptionFromErrorCode(code: error.code, details: null), stackTrace);
                return;
              }
              _errorReporter.report(error: error, stack: stackTrace, operation: 'watchUser');
              sink.addError(UnexpectedException(), stackTrace);
            },
          ),
        );
  }

  @override
  Future<void> createUser({required String userId, required String displayName, required String email}) async {
    try {
      await _firestore.collection(DatabaseConstants.usersCollection).doc(userId).set({
        'displayName': displayName,
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e, stackTrace) {
      debugPrint('Error in createUser: ${e.code}\n$stackTrace');
      _errorReporter.maybeReportFirebase(cause: e, stack: stackTrace, operation: 'createUser');
      throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in createUser', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: 'createUser');
      throw UnexpectedException();
    }
  }
}

@Riverpod(keepAlive: true)
UserRepository userRepository(Ref ref) {
  return FirebaseFirestoreUserRepository(firestore: ref.watch(firebaseFirestoreProvider), errorReporter: ref.watch(errorReportingServiceProvider));
}
