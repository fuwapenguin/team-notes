import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/note/tn_note_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/note/note.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/teams/team_detail_screen.dart';
import 'package:team_notes/presentation/widgets/form/tn_dialog.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  List<Override> overrides({required String userId, required Stream<Team?> team, Stream<List<Note>>? notes}) => [
    authIdChangesProvider.overrideWithValue(AsyncData(userId)),
    teamProvider(teamId: teamId).overrideWith((ref) => team),
    teamNotesProvider(teamId: teamId).overrideWith((ref) => notes ?? Stream.value([buildNote(updatedAt: DateTime(2026, 5, 1, 14, 30))])),
  ];

  testWidgets('an editor sees the notes and the new-note button', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const TeamDetailScreen(teamId: teamId),
      overrides: overrides(userId: editorId, team: Stream.value(buildTeam())),
    );
    await tester.pump();

    expect(find.text('Launch crew'), findsOneWidget);
    expect(find.text('Agenda'), findsOneWidget);
    expect(find.textContaining(loc.noteUpdatedAt('').trim()), findsOneWidget);
    expect(find.text(loc.newNoteButton), findsOneWidget);
    expect(find.text(loc.viewerReadOnlyNotice), findsNothing);

    await tester.tap(find.text(loc.newNoteButton));
    await tester.pumpAndSettle();
    expect(find.text(routeMarker(route: RoutingNames.noteCreate)), findsOneWidget);
  });

  testWidgets('a viewer gets the read-only notice and no new-note button', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const TeamDetailScreen(teamId: teamId),
      overrides: overrides(userId: viewerId, team: Stream.value(buildTeam())),
    );
    await tester.pump();

    expect(find.text(loc.viewerReadOnlyNotice), findsOneWidget);
    expect(find.text(loc.newNoteButton), findsNothing);
  });

  testWidgets('an empty team tells a viewer notes will appear', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const TeamDetailScreen(teamId: teamId),
      overrides: overrides(userId: viewerId, team: Stream.value(buildTeam()), notes: Stream.value(const [])),
    );
    await tester.pump();
    expect(find.text(loc.notesEmptyBodyViewer), findsOneWidget);
  });

  testWidgets('a team you were removed from reads as not available', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const TeamDetailScreen(teamId: teamId),
      overrides: overrides(userId: editorId, team: Stream.error(PermissionDeniedException())),
    );
    await tester.pump();
    expect(find.text(loc.teamGoneTitle), findsOneWidget);
  });

  testWidgets('a deleted team reads as not available', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const TeamDetailScreen(teamId: teamId),
      overrides: overrides(userId: editorId, team: Stream.value(null)),
    );
    await tester.pump();
    expect(find.text(loc.teamGoneTitle), findsOneWidget);
  });

  testWidgets('another failure shows the error state', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const TeamDetailScreen(teamId: teamId),
      overrides: overrides(userId: editorId, team: Stream.error(NetworkUnavailableException())),
    );
    await tester.pump();
    expect(find.text(loc.teamLoadError), findsOneWidget);
  });

  testWidgets('notes that fail to load show their own error', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const TeamDetailScreen(teamId: teamId),
      overrides: overrides(userId: editorId, team: Stream.value(buildTeam()), notes: Stream.error(NetworkUnavailableException())),
    );
    await tester.pump();
    expect(find.text(loc.notesLoadError), findsOneWidget);
  });

  group('team settings', () {
    late MockTnTeamService teamService;
    late MockTnAuthService authService;
    final soloTeam = buildTeam(roles: const {ownerId: TeamRole.owner});

    setUp(() {
      teamService = MockTnTeamService();
      authService = MockTnAuthService();
    });

    List<Override> settingsOverrides({required String userId, required Stream<Team?> team}) {
      when(authService.requireUserId()).thenReturn(userId);
      return [
        ...overrides(userId: userId, team: team),
        tnTeamServiceProvider.overrideWithValue(teamService),
        tnAuthServiceProvider.overrideWithValue(authService),
      ];
    }

    for (final userId in [editorId, viewerId]) {
      testWidgets('$userId sees neither rename nor delete', (tester) async {
        final loc = await pumpTestApp(
          tester: tester,
          child: const TeamDetailScreen(teamId: teamId),
          overrides: settingsOverrides(userId: userId, team: Stream.value(buildTeam())),
        );
        await tester.pump();

        expect(find.byTooltip(loc.membersTooltip), findsOneWidget);
        expect(find.byTooltip(loc.renameTeamTooltip), findsNothing);
        expect(find.byTooltip(loc.deleteTeamTooltip), findsNothing);
      });
    }

    testWidgets('the owner renames the team from a prefilled dialog', (tester) async {
      final loc = await pumpTestApp(
        tester: tester,
        child: const TeamDetailScreen(teamId: teamId),
        overrides: settingsOverrides(userId: ownerId, team: Stream.value(buildTeam())),
      );
      await tester.pump();

      await tester.tap(find.byTooltip(loc.renameTeamTooltip));
      await tester.pumpAndSettle();
      expect(find.text(loc.renameTeamTitle), findsOneWidget);
      expect(find.descendant(of: find.byType(TnDialog), matching: find.text('Launch crew')), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Ops crew');
      await tester.tap(find.text(loc.save));
      await tester.pumpAndSettle();

      verify(teamService.renameTeam(team: buildTeam(), userId: ownerId, name: 'Ops crew')).called(1);
      expect(find.byType(TnDialog), findsNothing);
      expect(find.text(loc.teamRenamed), findsOneWidget);
    });

    testWidgets('a blank name is caught in the dialog before the service', (tester) async {
      final loc = await pumpTestApp(
        tester: tester,
        child: const TeamDetailScreen(teamId: teamId),
        overrides: settingsOverrides(userId: ownerId, team: Stream.value(buildTeam())),
      );
      await tester.pump();

      await tester.tap(find.byTooltip(loc.renameTeamTooltip));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '   ');
      await tester.tap(find.text(loc.save));
      await tester.pump();

      expect(find.text(loc.fieldRequired), findsOneWidget);
      verifyNever(teamService.renameTeam(team: anyNamed('team'), userId: anyNamed('userId'), name: anyNamed('name')));
    });

    for (final locale in [en, nl]) {
      testWidgets('a refused rename stays in the dialog with the ${locale.languageCode} message', (tester) async {
        when(
          teamService.renameTeam(team: anyNamed('team'), userId: anyNamed('userId'), name: anyNamed('name')),
        ).thenThrow(PermissionDeniedException());
        final loc = await pumpTestApp(
          tester: tester,
          locale: locale,
          child: const TeamDetailScreen(teamId: teamId),
          overrides: settingsOverrides(userId: ownerId, team: Stream.value(buildTeam())),
        );
        await tester.pump();

        await tester.tap(find.byTooltip(loc.renameTeamTooltip));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), 'Ops crew');
        await tester.tap(find.text(loc.save));
        await tester.pump();
        await tester.pump();

        expect(find.descendant(of: find.byType(TnDialog), matching: find.text(loc.errorPermissionDenied)), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);

        await tester.enterText(find.byType(TextFormField), 'Ops crew 2');
        await tester.pump();
        expect(find.text(loc.errorPermissionDenied), findsNothing);
      });
    }

    testWidgets('with other members, delete explains what to do first and offers the members screen', (tester) async {
      final loc = await pumpTestApp(
        tester: tester,
        child: const TeamDetailScreen(teamId: teamId),
        overrides: settingsOverrides(userId: ownerId, team: Stream.value(buildTeam())),
      );
      await tester.pump();

      await tester.tap(find.byTooltip(loc.deleteTeamTooltip));
      await tester.pumpAndSettle();
      expect(find.text(loc.deleteTeamBlockedTitle), findsOneWidget);
      expect(find.text(loc.deleteTeamConfirm), findsNothing);

      await tester.tap(find.text(loc.deleteTeamBlockedMembersButton));
      await tester.pumpAndSettle();
      verifyNever(teamService.deleteTeam(team: anyNamed('team'), userId: anyNamed('userId')));
      expect(find.text(routeMarker(route: RoutingNames.members)), findsOneWidget);
    });

    testWidgets('the sole owner deletes after confirming, even when the team leaves the stream before the write returns', (tester) async {
      final teamStream = StreamController<Team?>.broadcast();
      addTearDown(teamStream.close);
      final write = Completer<void>();
      when(teamService.deleteTeam(team: soloTeam, userId: ownerId)).thenAnswer((_) => write.future);
      final loc = await pumpTestApp(
        tester: tester,
        child: const TeamDetailScreen(teamId: teamId),
        overrides: settingsOverrides(userId: ownerId, team: teamStream.stream),
      );
      teamStream.add(soloTeam);
      await tester.pump();
      await tester.pump();
      expect(find.text(soloTeam.name), findsOneWidget);

      await tester.tap(find.byTooltip(loc.deleteTeamTooltip));
      await tester.pumpAndSettle();
      expect(find.text(loc.deleteTeamBody), findsOneWidget);
      await tester.tap(find.text(loc.cancel));
      await tester.pumpAndSettle();
      verifyNever(teamService.deleteTeam(team: anyNamed('team'), userId: anyNamed('userId')));

      await tester.tap(find.byTooltip(loc.deleteTeamTooltip));
      await tester.pumpAndSettle();
      await tester.tap(find.text(loc.deleteTeamConfirm));
      await tester.pump();

      teamStream.add(null);
      await tester.pump();
      await tester.pump();
      expect(find.text(loc.teamGoneTitle), findsNothing);

      write.complete();
      await tester.pumpAndSettle();
      expect(find.text(loc.teamDeleted), findsOneWidget);
      expect(find.text(routeMarker(route: RoutingNames.teams)), findsOneWidget);
    });

    testWidgets('a refused delete whose team left the stream first returns to the team with the message', (tester) async {
      final teamStream = StreamController<Team?>.broadcast();
      addTearDown(teamStream.close);
      final write = Completer<void>();
      when(teamService.deleteTeam(team: soloTeam, userId: ownerId)).thenAnswer((_) => write.future);
      final loc = await pumpTestApp(
        tester: tester,
        child: const TeamDetailScreen(teamId: teamId),
        overrides: settingsOverrides(userId: ownerId, team: teamStream.stream),
      );
      teamStream.add(soloTeam);
      await tester.pump();
      await tester.pump();

      await tester.tap(find.byTooltip(loc.deleteTeamTooltip));
      await tester.pumpAndSettle();
      await tester.tap(find.text(loc.deleteTeamConfirm));
      await tester.pump();
      teamStream.add(null);
      await tester.pump();
      await tester.pump();

      write.completeError(PermissionDeniedException());
      await tester.pump();
      await tester.pump();
      expect(find.text(loc.errorPermissionDenied), findsOneWidget);
      expect(find.text(loc.teamGoneTitle), findsNothing);
      expect(find.text(soloTeam.name), findsOneWidget);
      expect(find.text(routeMarker(route: RoutingNames.teams)), findsNothing);

      teamStream.add(soloTeam);
      await tester.pump();
      teamStream.add(null);
      await tester.pump();
      await tester.pump();
      expect(find.text(loc.teamGoneTitle), findsOneWidget);
    });

    testWidgets('a refused delete that arrives after the team is back does not hide a later real delete', (tester) async {
      final teamStream = StreamController<Team?>.broadcast();
      addTearDown(teamStream.close);
      final write = Completer<void>();
      when(teamService.deleteTeam(team: soloTeam, userId: ownerId)).thenAnswer((_) => write.future);
      final loc = await pumpTestApp(
        tester: tester,
        child: const TeamDetailScreen(teamId: teamId),
        overrides: settingsOverrides(userId: ownerId, team: teamStream.stream),
      );
      teamStream.add(soloTeam);
      await tester.pump();
      await tester.pump();

      await tester.tap(find.byTooltip(loc.deleteTeamTooltip));
      await tester.pumpAndSettle();
      await tester.tap(find.text(loc.deleteTeamConfirm));
      await tester.pump();
      write.completeError(PermissionDeniedException());
      await tester.pump();
      await tester.pump();
      expect(find.text(loc.errorPermissionDenied), findsOneWidget);

      teamStream.add(null);
      await tester.pump();
      await tester.pump();
      expect(find.text(loc.teamGoneTitle), findsOneWidget);
    });

    testWidgets('a refused delete stays on the team with the message', (tester) async {
      when(teamService.deleteTeam(team: soloTeam, userId: ownerId)).thenThrow(PermissionDeniedException());
      final loc = await pumpTestApp(
        tester: tester,
        child: const TeamDetailScreen(teamId: teamId),
        overrides: settingsOverrides(userId: ownerId, team: Stream.value(soloTeam)),
      );
      await tester.pump();

      await tester.tap(find.byTooltip(loc.deleteTeamTooltip));
      await tester.pumpAndSettle();
      await tester.tap(find.text(loc.deleteTeamConfirm));
      await tester.pumpAndSettle();

      expect(find.text(loc.errorPermissionDenied), findsOneWidget);
      expect(find.text(soloTeam.name), findsOneWidget);
    });
  });
}
