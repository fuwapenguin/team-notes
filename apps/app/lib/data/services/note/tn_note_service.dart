import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_note_repository.dart';
import 'package:team_notes/domain/exceptions/note_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/note/note.dart';
import 'package:team_notes/domain/repository_interfaces/note_repository.dart';
import 'package:team_notes/domain/team/team.dart';

part 'tn_note_service.g.dart';

@Riverpod(keepAlive: true)
TnNoteService tnNoteService(Ref ref) => TnNoteService(noteRepository: ref.watch(noteRepositoryProvider));

@riverpod
Stream<List<Note>> teamNotes(Ref ref, {required String teamId}) => ref.watch(tnNoteServiceProvider).watchNotes(teamId: teamId);

class TnNoteService {
  TnNoteService({required this._noteRepository});

  final NoteRepository _noteRepository;

  Stream<List<Note>> watchNotes({required String teamId}) => _noteRepository.watchNotes(teamId: teamId);

  Future<String> createNote({required Team team, required String userId, required String title, required String body}) {
    if (!team.canWriteNotes(userId: userId)) throw PermissionDeniedException();
    final trimmedTitle = _validTitle(title: title);
    _checkBody(body: body);
    return _noteRepository.createNote(teamId: team.id, title: trimmedTitle, body: body, userId: userId);
  }

  Future<void> updateNote({required Team team, required String userId, required String noteId, required String title, required String body}) {
    if (!team.canWriteNotes(userId: userId)) throw PermissionDeniedException();
    final trimmedTitle = _validTitle(title: title);
    _checkBody(body: body);
    return _noteRepository.updateNote(teamId: team.id, noteId: noteId, title: trimmedTitle, body: body, userId: userId);
  }

  Future<void> deleteNote({required Team team, required String userId, required Note note}) {
    if (!team.canDeleteNote(userId: userId, note: note)) throw PermissionDeniedException();
    return _noteRepository.deleteNote(teamId: team.id, noteId: note.id);
  }

  String _validTitle({required String title}) {
    final trimmed = title.trim();
    if (trimmed.isEmpty || trimmed.length > NoteLimits.titleMaxLength) throw NoteTitleInvalidException();
    return trimmed;
  }

  void _checkBody({required String body}) {
    if (body.length > NoteLimits.bodyMaxLength) throw NoteBodyTooLongException();
  }
}
