import 'package:team_notes/domain/note/note.dart';

abstract class NoteRepository {
  Stream<List<Note>> watchNotes({required String teamId});

  Future<String> createNote({required String teamId, required String title, required String body, required String userId});

  Future<void> updateNote({required String teamId, required String noteId, required String title, required String body, required String userId});

  Future<void> deleteNote({required String teamId, required String noteId});
}
