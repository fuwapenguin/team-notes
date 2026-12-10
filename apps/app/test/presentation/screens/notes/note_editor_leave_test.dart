import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_user_repository.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/note/tn_note_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/localization/app_localizations.dart';
import 'package:team_notes/localization/tn_localizations_delegates.dart';
import 'package:team_notes/presentation/routing/tn_router.dart';
import 'package:team_notes/presentation/screens/notes/note_editor_screen.dart';
import 'package:team_notes/presentation/screens/teams/team_detail_screen.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/mocks.dart';

void main() {
  late StreamController<String?> authIds;
  late MockAuthRepository authRepository;
  late MockTnNoteService noteService;
  late ProviderContainer container;
  final note = buildNote(authorId: editorId);
  final otherNote = buildNote(id: 'note-2', authorId: editorId, title: 'Retro');
  final loc = lookupAppLocalizations(AppLocalizations.supportedLocales.first);
  const teamLocation = '/teams/$teamId';
  final noteLocation = '$teamLocation/notes/${note.id}';

  setUp(() {
    authIds = StreamController<String?>();
    addTearDown(authIds.close);
    authRepository = MockAuthRepository();
    when(authRepository.authIdChanges).thenAnswer((_) => authIds.stream);
    when(authRepository.isCurrentUserEmailVerified).thenReturn(true);
    when(authRepository.currentUserId).thenReturn(editorId);
    noteService = MockTnNoteService();
  });

  GoRouter router() => container.read(tnRouterProvider);

  String currentLocation() => router().routerDelegate.currentConfiguration.uri.toString();

  Future<void> openAt({required WidgetTester tester, required String location, Locale? locale}) async {
    tester.binding.platformDispatcher.defaultRouteNameTestValue = location;
    addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepository),
        userRepositoryProvider.overrideWithValue(MockUserRepository()),
        tnNoteServiceProvider.overrideWithValue(noteService),
        teamProvider(teamId: teamId).overrideWith((ref) => Stream.value(buildTeam())),
        teamNotesProvider(teamId: teamId).overrideWith((ref) => Stream.value([note, otherNote])),
      ],
    );
    addTearDown(container.dispose);
    authIds.add(editorId);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            locale: locale,
            localizationsDelegates: tnLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: ref.watch(tnRouterProvider),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorScreen), findsOneWidget);
  }

  Future<void> tapAppBarBack({required WidgetTester tester}) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  // What the web engine sends when the browser's back button lands on the previous entry.
  Future<void> browserBackTo({required WidgetTester tester, required String location}) async {
    await router().routeInformationProvider.didPushRouteInformation(RouteInformation(uri: Uri.parse(location)));
    await tester.pumpAndSettle();
  }

  testWidgets('an unchanged note goes back without asking', (tester) async {
    await openAt(tester: tester, location: noteLocation);

    await tapAppBarBack(tester: tester);

    expect(find.text(loc.discardChangesTitle), findsNothing);
    expect(find.byType(TeamDetailScreen), findsOneWidget);
    expect(currentLocation(), teamLocation);
  });

  testWidgets('an edited note asks before the app bar back: keep editing stays, discard leaves', (tester) async {
    await openAt(tester: tester, location: noteLocation);
    await tester.enterText(find.byType(TextFormField).first, 'Agenda v2');
    await tester.pump();

    await tapAppBarBack(tester: tester);
    expect(find.text(loc.discardChangesTitle), findsOneWidget);
    await tester.tap(find.text(loc.discardChangesKeepEditing));
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorScreen), findsOneWidget);
    expect(find.text('Agenda v2'), findsOneWidget);
    expect(currentLocation(), noteLocation);

    await tapAppBarBack(tester: tester);
    await tester.tap(find.text(loc.discardChangesConfirm));
    await tester.pumpAndSettle();
    expect(find.text(loc.discardChangesTitle), findsNothing);
    expect(find.byType(TeamDetailScreen), findsOneWidget);
    expect(currentLocation(), teamLocation);
  });

  testWidgets('the discard question reads in Dutch', (tester) async {
    final nlLoc = lookupAppLocalizations(const Locale('nl'));
    await openAt(tester: tester, location: noteLocation, locale: const Locale('nl'));
    await tester.enterText(find.byType(TextFormField).first, 'Agenda v2');
    await tester.pump();

    await tapAppBarBack(tester: tester);
    expect(find.text(nlLoc.discardChangesTitle), findsOneWidget);
    expect(find.text(nlLoc.discardChangesBody), findsOneWidget);
    await tester.tap(find.text(nlLoc.discardChangesConfirm));
    await tester.pumpAndSettle();
    expect(find.byType(TeamDetailScreen), findsOneWidget);
  });

  testWidgets('a save that finishes after the person opened another note leaves them there', (tester) async {
    final write = Completer<void>();
    when(
      noteService.updateNote(team: anyNamed('team'), userId: anyNamed('userId'), noteId: anyNamed('noteId'), title: anyNamed('title'), body: anyNamed('body')),
    ).thenAnswer((_) => write.future);
    await openAt(tester: tester, location: noteLocation);
    await tester.enterText(find.byType(TextFormField).first, 'Agenda v2');
    await tester.pump();
    await tester.tap(find.text(loc.save));
    await tester.pump();

    // The pending save keeps a spinner running, so this settles with timed pumps rather than pumpAndSettle.
    final otherLocation = '$teamLocation/notes/${otherNote.id}';
    await router().routeInformationProvider.didPushRouteInformation(RouteInformation(uri: Uri.parse(otherLocation)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(loc.discardChangesConfirm));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(otherNote.title), findsOneWidget);

    write.complete();
    await tester.pumpAndSettle();
    expect(find.text(loc.noteSaved), findsOneWidget);
    expect(currentLocation(), otherLocation);
    expect(find.text(otherNote.title), findsOneWidget);
  });

  testWidgets('an edited note asks before the system back', (tester) async {
    await openAt(tester: tester, location: noteLocation);
    await tester.enterText(find.byType(TextFormField).first, 'Agenda v2');
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(loc.discardChangesTitle), findsOneWidget);
    await tester.tap(find.text(loc.discardChangesConfirm));
    await tester.pumpAndSettle();
    expect(find.byType(TeamDetailScreen), findsOneWidget);
  });

  testWidgets('an edited note asks before the browser back: keep editing stays, discard leaves', (tester) async {
    await openAt(tester: tester, location: noteLocation);
    await tester.enterText(find.byType(TextFormField).first, 'Agenda v2');
    await tester.pump();

    await browserBackTo(tester: tester, location: teamLocation);
    expect(find.text(loc.discardChangesTitle), findsOneWidget);
    await tester.tap(find.text(loc.discardChangesKeepEditing));
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorScreen), findsOneWidget);
    expect(find.text('Agenda v2'), findsOneWidget);
    expect(currentLocation(), noteLocation);

    await browserBackTo(tester: tester, location: teamLocation);
    await tester.tap(find.text(loc.discardChangesConfirm));
    await tester.pumpAndSettle();
    expect(find.byType(TeamDetailScreen), findsOneWidget);
    expect(currentLocation(), teamLocation);
  });

  testWidgets('a new note with text asks before going back', (tester) async {
    await openAt(tester: tester, location: '$teamLocation/notes/new');
    await tester.enterText(find.byType(TextFormField).first, 'Draft');
    await tester.pump();

    await tapAppBarBack(tester: tester);
    expect(find.text(loc.discardChangesTitle), findsOneWidget);
  });

  testWidgets('a saved note leaves without asking', (tester) async {
    await openAt(tester: tester, location: noteLocation);
    await tester.enterText(find.byType(TextFormField).first, 'Agenda v2');
    await tester.pump();

    await tester.tap(find.text(loc.save));
    await tester.pumpAndSettle();

    verify(noteService.updateNote(team: anyNamed('team'), userId: editorId, noteId: note.id, title: 'Agenda v2', body: note.body)).called(1);
    expect(find.text(loc.discardChangesTitle), findsNothing);
    expect(find.text(loc.noteSaved), findsOneWidget);
    expect(find.byType(TeamDetailScreen), findsOneWidget);
    expect(currentLocation(), teamLocation);
  });

  testWidgets('a failed save keeps the guard', (tester) async {
    when(
      noteService.updateNote(team: anyNamed('team'), userId: anyNamed('userId'), noteId: anyNamed('noteId'), title: anyNamed('title'), body: anyNamed('body')),
    ).thenThrow(StateError('write refused'));
    await openAt(tester: tester, location: noteLocation);
    await tester.enterText(find.byType(TextFormField).first, 'Agenda v2');
    await tester.pump();
    await tester.tap(find.text(loc.save));
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorScreen), findsOneWidget);

    await tapAppBarBack(tester: tester);
    expect(find.text(loc.discardChangesTitle), findsOneWidget);
  });

  testWidgets('a deleted note leaves without asking, even with edits', (tester) async {
    when(authRepository.currentUserId).thenReturn(editorId);
    await openAt(tester: tester, location: noteLocation);
    await tester.enterText(find.byType(TextFormField).first, 'Agenda v2');
    await tester.pump();

    await tester.tap(find.byTooltip(loc.deleteNoteTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(loc.delete));
    await tester.pumpAndSettle();

    verify(noteService.deleteNote(team: anyNamed('team'), userId: editorId, note: note)).called(1);
    expect(find.text(loc.discardChangesTitle), findsNothing);
    expect(find.text(loc.noteDeleted), findsOneWidget);
    expect(currentLocation(), teamLocation);
  });

  testWidgets('a sign-out with unsaved edits does not hold the redirect to sign-in', (tester) async {
    await openAt(tester: tester, location: noteLocation);
    await tester.enterText(find.byType(TextFormField).first, 'Agenda v2');
    await tester.pump();

    authIds.add(null);
    await tester.pumpAndSettle();

    expect(find.text(loc.discardChangesTitle), findsNothing);
    expect(currentLocation(), startsWith('/sign-in'));
  });
}
