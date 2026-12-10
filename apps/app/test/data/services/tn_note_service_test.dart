import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/note/tn_note_service.dart';
import 'package:team_notes/domain/exceptions/note_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/note/note.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/mocks.dart';

void main() {
  late MockNoteRepository repository;
  late TnNoteService service;
  final team = buildTeam();

  setUp(() {
    repository = MockNoteRepository();
    service = TnNoteService(noteRepository: repository);
    when(
      repository.createNote(teamId: anyNamed('teamId'), title: anyNamed('title'), body: anyNamed('body'), userId: anyNamed('userId')),
    ).thenAnswer((_) async => 'n1');
  });

  test('an editor creates a note with a trimmed title and the body as typed', () async {
    expect(await service.createNote(team: team, userId: editorId, title: ' Agenda ', body: '  indented'), 'n1');
    verify(repository.createNote(teamId: teamId, title: 'Agenda', body: '  indented', userId: editorId)).called(1);
  });

  test('a viewer cannot create or update a note', () {
    expect(() => service.createNote(team: team, userId: viewerId, title: 'A', body: ''), throwsA(isA<PermissionDeniedException>()));
    expect(() => service.updateNote(team: team, userId: viewerId, noteId: 'n1', title: 'A', body: ''), throwsA(isA<PermissionDeniedException>()));
    verifyZeroInteractions(repository);
  });

  test('title and body limits are enforced at the boundary', () async {
    expect(() => service.createNote(team: team, userId: editorId, title: '  ', body: ''), throwsA(isA<NoteTitleInvalidException>()));
    expect(
      () => service.createNote(team: team, userId: editorId, title: 'x' * (NoteLimits.titleMaxLength + 1), body: ''),
      throwsA(isA<NoteTitleInvalidException>()),
    );
    expect(
      () => service.createNote(team: team, userId: editorId, title: 'A', body: 'x' * (NoteLimits.bodyMaxLength + 1)),
      throwsA(isA<NoteBodyTooLongException>()),
    );
    expect(await service.createNote(team: team, userId: editorId, title: 'x' * NoteLimits.titleMaxLength, body: 'x' * NoteLimits.bodyMaxLength), 'n1');
  });

  test('updateNote passes the editor as updatedBy', () async {
    await service.updateNote(team: team, userId: ownerId, noteId: 'n1', title: 'New', body: 'b');
    verify(repository.updateNote(teamId: teamId, noteId: 'n1', title: 'New', body: 'b', userId: ownerId)).called(1);
  });

  test('delete follows the rules: owner any, editor own, others refused', () async {
    final editorsNote = buildNote(authorId: editorId);
    await service.deleteNote(team: team, userId: ownerId, note: editorsNote);
    await service.deleteNote(team: team, userId: editorId, note: editorsNote);
    verify(repository.deleteNote(teamId: teamId, noteId: editorsNote.id)).called(2);

    expect(
      () => service.deleteNote(
        team: team,
        userId: editorId,
        note: buildNote(authorId: ownerId),
      ),
      throwsA(isA<PermissionDeniedException>()),
    );
    expect(() => service.deleteNote(team: team, userId: viewerId, note: editorsNote), throwsA(isA<PermissionDeniedException>()));
  });
}
