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
import 'package:team_notes/domain/exceptions/note_exceptions.dart';
import 'package:team_notes/domain/note/note.dart';
import 'package:team_notes/domain/repository_interfaces/note_repository.dart';

part 'firebase_firestore_note_repository.g.dart';

class FirebaseFirestoreNoteRepository implements NoteRepository {
  FirebaseFirestoreNoteRepository({required this._firestore, ErrorReportingService? errorReporter})
    : _errorReporter = errorReporter ?? ErrorReportingService.noop();

  final FirebaseFirestore _firestore;
  final ErrorReportingService _errorReporter;

  CollectionReference<Map<String, dynamic>> _notes({required String teamId}) =>
      _firestore.collection(DatabaseConstants.teamsCollection).doc(teamId).collection(DatabaseConstants.notesSubcollection);

  @override
  Stream<List<Note>> watchNotes({required String teamId}) {
    return _notes(teamId: teamId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) {
          final notes = <Note>[];
          for (final doc in snapshot.docs) {
            try {
              notes.add(Note.fromJson({...doc.data(), 'id': doc.id, 'teamId': teamId}));
            } catch (e, stackTrace) {
              // One malformed note must not hide the others; only the type is logged, never the text.
              debugPrintErrorType(label: 'Skipped a note in watchNotes', error: e, stackTrace: stackTrace);
              _errorReporter.report(error: e, stack: stackTrace, operation: 'watchNotes');
            }
          }
          return notes;
        })
        .transform(
          StreamTransformer<List<Note>, List<Note>>.fromHandlers(
            handleError: (error, stackTrace, sink) {
              debugPrintErrorType(label: 'Error in watchNotes', error: error, stackTrace: stackTrace);
              if (error is FirebaseException) {
                // Refused once the reader is out of the team; the team screen shows that as gone, so it is no defect to report.
                if (error.code != BackendErrors.firebasePermissionDenied) {
                  _errorReporter.maybeReportFirebase(cause: error, stack: stackTrace, operation: 'watchNotes');
                }
                sink.addError(FirebaseHelper.getExceptionFromErrorCode(code: error.code, details: null), stackTrace);
                return;
              }
              _errorReporter.report(error: error, stack: stackTrace, operation: 'watchNotes');
              sink.addError(UnexpectedException(), stackTrace);
            },
          ),
        );
  }

  @override
  Future<String> createNote({required String teamId, required String title, required String body, required String userId}) async {
    final ref = _notes(teamId: teamId).doc();
    await _write(
      operation: 'createNote',
      write: () => ref.set({
        'title': title,
        'body': body,
        'authorId': userId,
        'updatedBy': userId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
    return ref.id;
  }

  @override
  Future<void> updateNote({required String teamId, required String noteId, required String title, required String body, required String userId}) {
    return _write(
      operation: 'updateNote',
      write: () => _notes(teamId: teamId).doc(noteId).update({
        'title': title,
        'body': body,
        'updatedBy': userId,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  @override
  Future<void> deleteNote({required String teamId, required String noteId}) {
    return _write(
      operation: 'deleteNote',
      write: () => _notes(teamId: teamId).doc(noteId).delete(),
    );
  }

  Future<void> _write({required String operation, required Future<void> Function() write}) async {
    try {
      await write();
    } on FirebaseException catch (e, stackTrace) {
      debugPrint('Error in $operation: ${e.code}\n$stackTrace');
      _errorReporter.maybeReportFirebase(cause: e, stack: stackTrace, operation: operation);
      // Here a missing document is the note, not the team the shared mapping assumes.
      if (e.code == BackendErrors.firebaseNotFound) throw NoteNotFoundException();
      throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: null);
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in $operation', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: operation);
      throw UnexpectedException();
    }
  }
}

@Riverpod(keepAlive: true)
NoteRepository noteRepository(Ref ref) {
  return FirebaseFirestoreNoteRepository(firestore: ref.watch(firebaseFirestoreProvider), errorReporter: ref.watch(errorReportingServiceProvider));
}
