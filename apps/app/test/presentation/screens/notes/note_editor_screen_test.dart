import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/note/tn_note_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/note/note.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/localization/app_localizations.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/notes/note_editor_screen.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnNoteService noteService;
  late MockTnAuthService authService;
  final team = buildTeam();
  final note = buildNote(authorId: editorId);

  setUp(() {
    noteService = MockTnNoteService();
    authService = MockTnAuthService();
  });

  List<Override> overridesFor({required String userId, Stream<List<Note>>? notes}) {
    when(authService.requireUserId()).thenReturn(userId);
    return [
      authIdChangesProvider.overrideWithValue(AsyncData(userId)),
      tnAuthServiceProvider.overrideWithValue(authService),
      tnNoteServiceProvider.overrideWithValue(noteService),
      teamProvider(teamId: teamId).overrideWith((ref) => Stream.value(team)),
      teamNotesProvider(teamId: teamId).overrideWith((ref) => notes ?? Stream.value([note])),
    ];
  }

  Future<AppLocalizations> pumpEditor({required WidgetTester tester, required String userId, String? noteId}) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: NoteEditorScreen(teamId: teamId, noteId: noteId),
      overrides: overridesFor(userId: userId),
    );
    await tester.pump();
    return loc;
  }

  bool isReadOnly(WidgetTester tester, int index) => tester.widget<EditableText>(find.byType(EditableText).at(index)).readOnly;

  testWidgets('a viewer sees the note read-only, without save or delete', (tester) async {
    final loc = await pumpEditor(tester: tester, userId: viewerId, noteId: note.id);

    expect(find.widgetWithText(AppBar, loc.noteEditorReadTitle), findsOneWidget);
    expect(find.text(note.title), findsOneWidget);
    expect(isReadOnly(tester, 0), isTrue);
    expect(isReadOnly(tester, 1), isTrue);
    expect(find.text(loc.save), findsNothing);
    expect(find.byTooltip(loc.deleteNoteTooltip), findsNothing);
  });

  testWidgets('the author edits and saves the note', (tester) async {
    final loc = await pumpEditor(tester: tester, userId: editorId, noteId: note.id);

    expect(find.text(loc.noteEditorEditTitle), findsOneWidget);
    expect(isReadOnly(tester, 0), isFalse);
    expect(find.byTooltip(loc.deleteNoteTooltip), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Agenda v2');
    await tester.tap(find.text(loc.save));
    await tester.pump();

    verify(noteService.updateNote(team: team, userId: editorId, noteId: note.id, title: 'Agenda v2', body: note.body)).called(1);
    await tester.pumpAndSettle();
    expect(find.text(loc.noteSaved), findsOneWidget);
    expect(find.text(routeMarker(route: RoutingNames.teamDetail)), findsOneWidget);
  });

  testWidgets('another editor can edit but not delete the note', (tester) async {
    final otherEditorTeam = buildTeam(roles: const {ownerId: TeamRole.owner, editorId: TeamRole.editor, 'editor-2': TeamRole.editor});
    when(authService.requireUserId()).thenReturn('editor-2');
    final loc = await pumpTestApp(
      tester: tester,
      child: NoteEditorScreen(teamId: teamId, noteId: note.id),
      overrides: [
        authIdChangesProvider.overrideWithValue(const AsyncData('editor-2')),
        tnAuthServiceProvider.overrideWithValue(authService),
        tnNoteServiceProvider.overrideWithValue(noteService),
        teamProvider(teamId: teamId).overrideWith((ref) => Stream.value(otherEditorTeam)),
        teamNotesProvider(teamId: teamId).overrideWith((ref) => Stream.value([note])),
      ],
    );
    await tester.pump();

    expect(find.text(loc.save), findsOneWidget);
    expect(find.byTooltip(loc.deleteNoteTooltip), findsNothing);
  });

  testWidgets('the owner deletes after confirming', (tester) async {
    final loc = await pumpEditor(tester: tester, userId: ownerId, noteId: note.id);

    await tester.tap(find.byTooltip(loc.deleteNoteTooltip));
    await tester.pumpAndSettle();
    expect(find.text(loc.deleteNoteTitle), findsOneWidget);

    await tester.tap(find.text(loc.cancel));
    await tester.pumpAndSettle();
    verifyNever(noteService.deleteNote(team: anyNamed('team'), userId: anyNamed('userId'), note: anyNamed('note')));

    await tester.tap(find.byTooltip(loc.deleteNoteTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(loc.delete));
    await tester.pump();
    verify(noteService.deleteNote(team: team, userId: ownerId, note: note)).called(1);
    await tester.pumpAndSettle();
    expect(find.text(routeMarker(route: RoutingNames.teamDetail)), findsOneWidget);
  });

  testWidgets('a new note needs a title, and a refused save shows the localized error', (tester) async {
    when(
      noteService.createNote(team: anyNamed('team'), userId: anyNamed('userId'), title: anyNamed('title'), body: anyNamed('body')),
    ).thenThrow(PermissionDeniedException());
    final loc = await pumpEditor(tester: tester, userId: editorId);

    expect(find.text(loc.noteEditorNewTitle), findsWidgets);
    await tester.tap(find.text(loc.save));
    await tester.pump();
    expect(find.text(loc.fieldRequired), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Fresh');
    await tester.tap(find.text(loc.save));
    await tester.pump();
    await tester.pump();
    expect(find.text(loc.errorPermissionDenied), findsOneWidget);
  });

  testWidgets('a note that no longer exists shows the not-found state', (tester) async {
    final loc = await pumpEditor(tester: tester, userId: editorId, noteId: 'gone');
    expect(find.text(loc.noteNotFound), findsOneWidget);
  });

  testWidgets('a delete whose note leaves the live list before the write returns still confirms and leaves', (tester) async {
    final notes = StreamController<List<Note>>.broadcast();
    addTearDown(notes.close);
    final write = Completer<void>();
    when(noteService.deleteNote(team: team, userId: ownerId, note: note)).thenAnswer((_) => write.future);
    final loc = await pumpTestApp(
      tester: tester,
      child: NoteEditorScreen(teamId: teamId, noteId: note.id),
      overrides: overridesFor(userId: ownerId, notes: notes.stream),
    );
    notes.add([note]);
    await tester.pump();

    await tester.tap(find.byTooltip(loc.deleteNoteTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(loc.delete));
    await tester.pump();

    notes.add(const []);
    await tester.pump();
    await tester.pump();
    expect(find.text(loc.noteNotFound), findsNothing);
    expect(find.text(note.title), findsOneWidget);

    write.complete();
    await tester.pumpAndSettle();
    expect(find.text(loc.noteDeleted), findsOneWidget);
    expect(find.text(routeMarker(route: RoutingNames.teamDetail)), findsOneWidget);
  });

  testWidgets('a refused delete whose note left the live list first keeps the form, the edits and the message', (tester) async {
    final notes = StreamController<List<Note>>.broadcast();
    addTearDown(notes.close);
    final write = Completer<void>();
    when(noteService.deleteNote(team: team, userId: ownerId, note: note)).thenAnswer((_) => write.future);
    final loc = await pumpTestApp(
      tester: tester,
      child: NoteEditorScreen(teamId: teamId, noteId: note.id),
      overrides: overridesFor(userId: ownerId, notes: notes.stream),
    );
    notes.add([note]);
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).first, 'Agenda v2');

    await tester.tap(find.byTooltip(loc.deleteNoteTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(loc.delete));
    await tester.pump();
    notes.add(const []);
    await tester.pump();
    await tester.pump();

    write.completeError(PermissionDeniedException());
    await tester.pump();
    await tester.pump();
    expect(find.text(loc.errorPermissionDenied), findsOneWidget);
    expect(find.text(loc.noteNotFound), findsNothing);
    expect(find.text('Agenda v2'), findsOneWidget);
    expect(find.text(routeMarker(route: RoutingNames.teamDetail)), findsNothing);

    notes.add([note]);
    await tester.pump();
    expect(find.text('Agenda v2'), findsOneWidget);

    notes.add(const []);
    await tester.pump();
    expect(find.text(loc.noteNotFound), findsOneWidget);
  });

  testWidgets('a note removed by someone else while it is open still reads as gone', (tester) async {
    final notes = StreamController<List<Note>>.broadcast();
    addTearDown(notes.close);
    final loc = await pumpTestApp(
      tester: tester,
      child: NoteEditorScreen(teamId: teamId, noteId: note.id),
      overrides: overridesFor(userId: ownerId, notes: notes.stream),
    );
    notes.add([note]);
    await tester.pump();
    expect(find.text(note.title), findsOneWidget);

    notes.add(const []);
    await tester.pump();
    await tester.pump();
    expect(find.text(loc.noteNotFound), findsOneWidget);
  });

  for (final locale in [en, nl]) {
    testWidgets('a viewer on the new-note route gets the ${locale.languageCode} not-allowed state and a way back to the team', (tester) async {
      when(authService.requireUserId()).thenReturn(viewerId);
      final loc = await pumpTestApp(
        tester: tester,
        locale: locale,
        child: const NoteEditorScreen(teamId: teamId),
        overrides: overridesFor(userId: viewerId),
      );
      await tester.pump();

      expect(find.text(loc.noteCreateNotAllowedTitle), findsOneWidget);
      expect(find.text(loc.noteCreateNotAllowedBody), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.text(loc.save), findsNothing);

      await tester.tap(find.text(loc.backToTeam));
      await tester.pumpAndSettle();
      expect(find.text(routeMarker(route: RoutingNames.teamDetail)), findsOneWidget);
    });
  }
}
