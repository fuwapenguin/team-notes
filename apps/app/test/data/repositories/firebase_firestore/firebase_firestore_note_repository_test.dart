import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_note_repository.dart';
import 'package:team_notes/data/services/analytics/error_report_classifier.dart';
import 'package:team_notes/data/services/analytics/error_reporting_service.dart';
import 'package:team_notes/domain/constants/backend_errors.dart';
import 'package:team_notes/domain/constants/database_constants.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/note_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/note/note.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/recording_crash_reporter.dart';
import '../../../helpers/silence_debug_print.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirebaseFirestoreNoteRepository repository;

  CollectionReference<Map<String, dynamic>> notes() =>
      firestore.collection(DatabaseConstants.teamsCollection).doc(teamId).collection(DatabaseConstants.notesSubcollection);

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = FirebaseFirestoreNoteRepository(firestore: firestore);
  });

  test('createNote writes the contract fields with author and server timestamps', () async {
    final id = await repository.createNote(teamId: teamId, title: 'Agenda', body: 'Items', userId: editorId);
    final data = (await notes().doc(id).get()).data()!;

    expect(data.keys.toSet(), {'title', 'body', 'authorId', 'updatedBy', 'createdAt', 'updatedAt'});
    expect(data['authorId'], editorId);
    expect(data['updatedBy'], editorId);
    expect(data['createdAt'], isA<Timestamp>());
  });

  test('updateNote changes only title, body, updatedBy and updatedAt', () async {
    final id = await repository.createNote(teamId: teamId, title: 'Agenda', body: 'Items', userId: editorId);
    await repository.updateNote(teamId: teamId, noteId: id, title: 'Agenda v2', body: 'More', userId: ownerId);
    final data = (await notes().doc(id).get()).data()!;

    expect(data['title'], 'Agenda v2');
    expect(data['body'], 'More');
    expect(data['authorId'], editorId);
    expect(data['updatedBy'], ownerId);
  });

  test('watchNotes maps the team id, newest first, and deleteNote removes one', () async {
    await notes().doc('old').set({'title': 'Old', 'body': '', 'authorId': editorId, 'updatedBy': editorId, 'updatedAt': Timestamp.fromDate(DateTime(2026))});
    await notes().doc('new').set({'title': 'New', 'body': '', 'authorId': editorId, 'updatedBy': editorId, 'updatedAt': Timestamp.fromDate(DateTime(2027))});

    final listed = await repository.watchNotes(teamId: teamId).first;
    expect(listed.map((note) => note.id), ['new', 'old']);
    expect(listed.every((note) => note.teamId == teamId), isTrue);

    await repository.deleteNote(teamId: teamId, noteId: 'old');
    expect((await repository.watchNotes(teamId: teamId).first).map((note) => note.id), ['new']);
  });

  group('failures', () {
    silenceDebugPrint();

    test('watchNotes skips a malformed note', () async {
      await notes().doc('good').set({'title': 'Good', 'body': '', 'authorId': editorId, 'updatedBy': editorId, 'updatedAt': Timestamp.now()});
      await notes().doc('bad').set({'body': 'no title', 'updatedAt': Timestamp.now()});
      expect((await repository.watchNotes(teamId: teamId).first).map((note) => note.id), ['good']);
    });

    test('updateNote on a missing note throws NoteNotFoundException', () async {
      await expectLater(
        repository.updateNote(teamId: teamId, noteId: 'missing', title: 't', body: '', userId: editorId),
        throwsA(isA<NoteNotFoundException>()),
      );
    });

    test('a refused write maps to PermissionDeniedException', () async {
      whenCalling(Invocation.method(#delete, null)).on(notes().doc('n')).thenThrow(FirebaseException(plugin: 'firestore', code: 'permission-denied'));
      await expectLater(repository.deleteNote(teamId: teamId, noteId: 'n'), throwsA(isA<PermissionDeniedException>()));
    });

    test('a non-Firebase failure becomes UnexpectedException', () async {
      whenCalling(Invocation.method(#update, null)).on(notes().doc('n')).thenThrow(Exception('disk full'));
      await expectLater(repository.updateNote(teamId: teamId, noteId: 'n', title: 't', body: '', userId: editorId), throwsA(isA<UnexpectedException>()));
    });
  });
  group('a refused notes listener', () {
    silenceDebugPrint();
    late RecordingCrashReporter reporter;

    Stream<List<Note>> watchRefused({required String code}) {
      reporter = RecordingCrashReporter();
      final firestore = MockFirebaseFirestore();
      final teams = MockCollectionReference();
      final team = MockDocumentReference();
      final notes = MockCollectionReference();
      final ordered = MockQuery();
      when(firestore.collection(DatabaseConstants.teamsCollection)).thenReturn(teams);
      when(teams.doc(teamId)).thenReturn(team);
      when(team.collection(DatabaseConstants.notesSubcollection)).thenReturn(notes);
      when(notes.orderBy('updatedAt', descending: true)).thenReturn(ordered);
      when(ordered.snapshots()).thenAnswer((_) => Stream.error(FirebaseException(plugin: 'cloud_firestore', code: code)));
      return FirebaseFirestoreNoteRepository(
        firestore: firestore,
        errorReporter: ErrorReportingService(crashReporter: reporter),
      ).watchNotes(teamId: teamId);
    }

    test('permission-denied fails the stream as PermissionDeniedException without a report', () async {
      await expectLater(watchRefused(code: BackendErrors.firebasePermissionDenied), emitsError(isA<PermissionDeniedException>()));
      expect(reporter.reports, isEmpty);
    });

    test('another code is still reported', () async {
      await expectLater(watchRefused(code: ErrorReportClassifier.contentionCodes.first), emitsError(isA<UnexpectedException>()));
      expect(reporter.reports.map((report) => report.reason), ['watchNotes']);
    });
  });
}
