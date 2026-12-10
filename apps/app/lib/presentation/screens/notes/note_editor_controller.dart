import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/note/tn_note_service.dart';
import 'package:team_notes/domain/note/note.dart';
import 'package:team_notes/domain/team/team.dart';

part 'note_editor_controller.g.dart';

enum NoteEditorOutcome { saved, deleted }

/// Its value is what the last action did, so the screen can tell its own delete from a note that vanished.
@riverpod
class NoteEditorController extends _$NoteEditorController {
  @override
  FutureOr<NoteEditorOutcome?> build() => null;

  /// Creates the note when [noteId] is null. True when it was saved; the error is in [state] otherwise.
  Future<bool> save({required Team team, required String? noteId, required String title, required String body}) {
    return _run(
      outcome: NoteEditorOutcome.saved,
      action: () async {
        final userId = ref.read(tnAuthServiceProvider).requireUserId();
        final service = ref.read(tnNoteServiceProvider);
        if (noteId == null) {
          await service.createNote(team: team, userId: userId, title: title, body: body);
        } else {
          await service.updateNote(team: team, userId: userId, noteId: noteId, title: title, body: body);
        }
      },
    );
  }

  Future<bool> delete({required Team team, required Note note}) {
    return _run(
      outcome: NoteEditorOutcome.deleted,
      action: () {
        final userId = ref.read(tnAuthServiceProvider).requireUserId();
        return ref.read(tnNoteServiceProvider).deleteNote(team: team, userId: userId, note: note);
      },
    );
  }

  Future<bool> _run({required NoteEditorOutcome outcome, required Future<void> Function() action}) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      await action();
      return outcome;
    });
    if (!ref.mounted) return false;
    state = result;
    return !result.hasError;
  }
}
