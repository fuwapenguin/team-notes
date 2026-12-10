import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/note/tn_note_service.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/exceptions/note_exceptions.dart';
import 'package:team_notes/presentation/screens/notes/note_editor_controller.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnNoteService noteService;
  late MockTnAuthService authService;
  late ProviderContainer container;
  final team = buildTeam();

  setUp(() {
    noteService = MockTnNoteService();
    authService = MockTnAuthService();
    when(authService.requireUserId()).thenReturn(editorId);
    container = ProviderContainer(overrides: [tnNoteServiceProvider.overrideWithValue(noteService), tnAuthServiceProvider.overrideWithValue(authService)]);
    addTearDown(container.dispose);
    container.listen(noteEditorControllerProvider, (_, _) {});
  });

  NoteEditorController controller() => container.read(noteEditorControllerProvider.notifier);

  test('save without an id creates, with an id updates', () async {
    expect(await controller().save(team: team, noteId: null, title: 'A', body: 'b'), isTrue);
    verify(noteService.createNote(team: team, userId: editorId, title: 'A', body: 'b')).called(1);

    expect(await controller().save(team: team, noteId: 'n1', title: 'A', body: 'b'), isTrue);
    verify(noteService.updateNote(team: team, userId: editorId, noteId: 'n1', title: 'A', body: 'b')).called(1);
    expect(container.read(noteEditorControllerProvider), isA<AsyncData<void>>());
  });

  test('a failed save returns false and keeps the typed error', () async {
    when(noteService.createNote(team: team, userId: editorId, title: '', body: '')).thenThrow(NoteTitleInvalidException());
    expect(await controller().save(team: team, noteId: null, title: '', body: ''), isFalse);
    expect(container.read(noteEditorControllerProvider), isAsyncErrorOf<NoteTitleInvalidException>());
  });

  test('delete fails cleanly when the session has ended', () async {
    when(authService.requireUserId()).thenThrow(UserNotAuthenticatedException());
    expect(await controller().delete(team: team, note: buildNote()), isFalse);
    expect(container.read(noteEditorControllerProvider), isAsyncErrorOf<UserNotAuthenticatedException>());
    verifyNever(noteService.deleteNote(team: anyNamed('team'), userId: anyNamed('userId'), note: anyNamed('note')));
  });

  test('the state names what succeeded, so the screen can tell its own delete from a vanished note', () async {
    expect(container.read(noteEditorControllerProvider).value, isNull);

    expect(await controller().save(team: team, noteId: 'n1', title: 'A', body: 'b'), isTrue);
    expect(container.read(noteEditorControllerProvider).value, NoteEditorOutcome.saved);

    expect(await controller().delete(team: team, note: buildNote()), isTrue);
    expect(container.read(noteEditorControllerProvider).value, NoteEditorOutcome.deleted);
  });
}
