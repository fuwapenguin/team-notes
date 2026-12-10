import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/firebase/firebase_firestore_provider.dart';
import 'package:team_notes/data/helpers/error_type_log.dart';
import 'package:team_notes/data/helpers/firebase_helper.dart';
import 'package:team_notes/data/services/analytics/error_reporting_service.dart';
import 'package:team_notes/domain/constants/backend_errors.dart';
import 'package:team_notes/domain/constants/database_constants.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/repository_interfaces/team_repository.dart';
import 'package:team_notes/domain/team/team.dart';

part 'firebase_firestore_team_repository.g.dart';

class FirebaseFirestoreTeamRepository implements TeamRepository {
  FirebaseFirestoreTeamRepository({required this._firestore, ErrorReportingService? errorReporter})
    : _errorReporter = errorReporter ?? ErrorReportingService.noop();

  final FirebaseFirestore _firestore;
  final ErrorReportingService _errorReporter;

  CollectionReference<Map<String, dynamic>> get _teams => _firestore.collection(DatabaseConstants.teamsCollection);

  @override
  Stream<List<Team>> watchTeams({required String userId}) {
    // The member filter is what the read rule checks; a query without it is refused as a whole.
    return _teams
        .where('memberIds', arrayContains: userId)
        .snapshots()
        .map((snapshot) {
          final teams = <Team>[];
          for (final doc in snapshot.docs) {
            try {
              teams.add(Team.fromJson({...doc.data(), 'id': doc.id}));
            } catch (e, stackTrace) {
              // One malformed team must not hide the others; only the type is logged, never the name.
              debugPrintErrorType(label: 'Skipped a team in watchTeams', error: e, stackTrace: stackTrace);
              _errorReporter.report(error: e, stack: stackTrace, operation: 'watchTeams');
            }
          }
          // Sorted here: ordering by name next to array-contains would need a composite index.
          teams.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
          return teams;
        })
        .transform(_errorTransformer<List<Team>>(operation: 'watchTeams'));
  }

  @override
  Stream<Team?> watchTeam({required String teamId}) {
    return _teams
        .doc(teamId)
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();
          if (data == null) return null;
          return Team.fromJson({...data, 'id': snapshot.id});
        })
        .transform(
          StreamTransformer<Team?, Team?>.fromHandlers(
            handleError: (error, stackTrace, sink) {
              // The rules refuse a team to someone no longer in it (left, removed or deleted): that is the gone state, not a defect.
              if (error is FirebaseException && error.code == BackendErrors.firebasePermissionDenied) {
                debugPrint('watchTeam: permission-denied for team $teamId, read as gone');
                sink.add(null);
                return;
              }
              sink.addError(error, stackTrace);
            },
          ),
        )
        .transform(_errorTransformer<Team?>(operation: 'watchTeam'));
  }

  @override
  Future<String> createTeam({required String name, required String ownerId}) async {
    try {
      final ref = _teams.doc();
      await ref.set({
        'name': name,
        'ownerId': ownerId,
        'memberIds': [ownerId],
        'roles': {ownerId: TeamRole.owner.name},
        'createdAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } on FirebaseException catch (e, stackTrace) {
      debugPrint('Error in createTeam: ${e.code}\n$stackTrace');
      _errorReporter.maybeReportFirebase(cause: e, stack: stackTrace, operation: 'createTeam');
      throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in createTeam', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: 'createTeam');
      throw UnexpectedException();
    }
  }

  @override
  Future<void> renameTeam({required String teamId, required String name}) {
    return _write(operation: 'renameTeam', write: () => _teams.doc(teamId).update({'name': name}));
  }

  @override
  Future<void> deleteTeam({required String teamId}) {
    return _write(operation: 'deleteTeam', write: () => _teams.doc(teamId).delete());
  }

  Future<void> _write({required String operation, required Future<void> Function() write}) async {
    try {
      await write();
    } on FirebaseException catch (e, stackTrace) {
      debugPrint('Error in $operation: ${e.code}\n$stackTrace');
      _errorReporter.maybeReportFirebase(cause: e, stack: stackTrace, operation: operation);
      throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in $operation', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: operation);
      throw UnexpectedException();
    }
  }

  StreamTransformer<T, T> _errorTransformer<T>({required String operation}) {
    return StreamTransformer<T, T>.fromHandlers(
      handleError: (error, stackTrace, sink) {
        debugPrintErrorType(label: 'Error in $operation', error: error, stackTrace: stackTrace);
        if (error is FirebaseException) {
          _errorReporter.maybeReportFirebase(cause: error, stack: stackTrace, operation: operation);
          sink.addError(FirebaseHelper.getExceptionFromErrorCode(code: error.code, details: null), stackTrace);
          return;
        }
        _errorReporter.report(error: error, stack: stackTrace, operation: operation);
        sink.addError(UnexpectedException(), stackTrace);
      },
    );
  }
}

@Riverpod(keepAlive: true)
TeamRepository teamRepository(Ref ref) {
  return FirebaseFirestoreTeamRepository(firestore: ref.watch(firebaseFirestoreProvider), errorReporter: ref.watch(errorReportingServiceProvider));
}
