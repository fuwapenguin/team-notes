import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/teams/teams_screen.dart';
import 'package:team_notes/presentation/widgets/form/tn_dialog.dart';
import 'package:team_notes/presentation/widgets/loading/tn_skeleton.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  testWidgets('shows a skeleton while loading', (tester) async {
    await pumpTestApp(
      tester: tester,
      child: const TeamsScreen(),
      overrides: [userTeamsProvider.overrideWith((ref) => const Stream.empty()), authIdChangesProvider.overrideWithValue(const AsyncData(ownerId))],
    );
    expect(find.byType(TnSkeletonList), findsOneWidget);
  });

  testWidgets('shows the empty state in Dutch', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      locale: nl,
      child: const TeamsScreen(),
      overrides: [userTeamsProvider.overrideWith((ref) => Stream.value(const [])), authIdChangesProvider.overrideWithValue(const AsyncData(ownerId))],
    );
    await tester.pump();
    expect(find.text(loc.teamsEmptyTitle), findsOneWidget);
    expect(find.text(loc.teamsEmptyBody), findsOneWidget);
  });

  testWidgets('shows the error state with a retry', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const TeamsScreen(),
      overrides: [
        userTeamsProvider.overrideWith((ref) => Stream.error(PermissionDeniedException())),
        authIdChangesProvider.overrideWithValue(const AsyncData(ownerId)),
      ],
    );
    await tester.pump();
    expect(find.text(loc.teamsLoadError), findsOneWidget);
    expect(find.text(loc.retry), findsOneWidget);
  });

  testWidgets('lists teams with the person\'s role and opens one', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const TeamsScreen(),
      overrides: [
        userTeamsProvider.overrideWith((ref) => Stream.value([buildTeam()])),
        authIdChangesProvider.overrideWithValue(const AsyncData(viewerId)),
      ],
    );
    await tester.pump();

    expect(find.text('Launch crew'), findsOneWidget);
    expect(find.text('${loc.teamRoleViewer} · ${loc.teamMemberCount(3)}'), findsOneWidget);

    await tester.tap(find.text('Launch crew'));
    await tester.pumpAndSettle();
    expect(find.text(routeMarker(route: RoutingNames.teamDetail)), findsOneWidget);
  });

  testWidgets('creating a team opens it', (tester) async {
    final teamService = MockTnTeamService();
    final authService = MockTnAuthService();
    when(authService.requireUserId()).thenReturn(ownerId);
    when(teamService.createTeam(name: anyNamed('name'), ownerId: anyNamed('ownerId'))).thenAnswer((_) async => 'new-team');
    final loc = await pumpTestApp(
      tester: tester,
      child: const TeamsScreen(),
      overrides: [
        userTeamsProvider.overrideWith((ref) => Stream.value(const <Team>[])),
        authIdChangesProvider.overrideWithValue(const AsyncData(ownerId)),
        tnTeamServiceProvider.overrideWithValue(teamService),
        tnAuthServiceProvider.overrideWithValue(authService),
      ],
    );
    await tester.pump();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(loc.createTeamSubmit));
    await tester.pump();
    expect(find.text(loc.fieldRequired), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Design');
    await tester.tap(find.text(loc.createTeamSubmit));
    await tester.pumpAndSettle();

    verify(teamService.createTeam(name: 'Design', ownerId: ownerId)).called(1);
    expect(find.text(routeMarker(route: RoutingNames.teamDetail)), findsOneWidget);
  });

  testWidgets('a refused team name keeps the dialog open with the message', (tester) async {
    final teamService = MockTnTeamService();
    final authService = MockTnAuthService();
    when(authService.requireUserId()).thenReturn(ownerId);
    when(teamService.createTeam(name: anyNamed('name'), ownerId: anyNamed('ownerId'))).thenThrow(TeamNameInvalidException());
    final loc = await pumpTestApp(
      tester: tester,
      child: const TeamsScreen(),
      overrides: [
        userTeamsProvider.overrideWith((ref) => Stream.value(const <Team>[])),
        authIdChangesProvider.overrideWithValue(const AsyncData(ownerId)),
        tnTeamServiceProvider.overrideWithValue(teamService),
        tnAuthServiceProvider.overrideWithValue(authService),
      ],
    );
    await tester.pump();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Design');
    await tester.tap(find.text(loc.createTeamSubmit));
    await tester.pump();
    await tester.pump();

    expect(find.descendant(of: find.byType(TnDialog), matching: find.text(loc.errorTeamNameInvalid(TeamLimits.nameMaxLength))), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tester.enterText(find.byType(TextFormField), 'Design team');
    await tester.pump();
    expect(find.text(loc.errorTeamNameInvalid(TeamLimits.nameMaxLength)), findsNothing);
  });
}
