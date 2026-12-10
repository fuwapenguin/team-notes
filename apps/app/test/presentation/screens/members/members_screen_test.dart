import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/member/tn_member_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/members/members_screen.dart';
import 'package:team_notes/presentation/widgets/form/tn_dialog.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnMemberService memberService;
  late MockTnAuthService authService;
  final team = buildTeam();

  setUp(() {
    memberService = MockTnMemberService();
    authService = MockTnAuthService();
    when(memberService.newOpId()).thenReturn('op-12345678');
  });

  List<Override> overrides({required String userId}) {
    when(authService.requireUserId()).thenReturn(userId);
    return [
      authIdChangesProvider.overrideWithValue(AsyncData(userId)),
      tnAuthServiceProvider.overrideWithValue(authService),
      tnMemberServiceProvider.overrideWithValue(memberService),
      teamProvider(teamId: teamId).overrideWith((ref) => Stream.value(team)),
    ];
  }

  testWidgets('the owner sees every member, "You" for themself, and remove only for others', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const MembersScreen(teamId: teamId),
      overrides: overrides(userId: ownerId),
    );
    await tester.pump();

    expect(find.text(loc.memberYou), findsOneWidget);
    expect(find.text(editorId), findsOneWidget);
    expect(find.text(viewerId), findsOneWidget);
    expect(find.byTooltip(loc.removeMemberTooltip), findsNWidgets(2));
    expect(find.text(loc.addMemberButton), findsOneWidget);
    expect(find.text(loc.leaveTeamButton), findsNothing);
  });

  testWidgets('the owner adds a member by email and role', (tester) async {
    when(
      memberService.addMember(team: anyNamed('team'), userId: anyNamed('userId'), email: anyNamed('email'), role: anyNamed('role'), opId: anyNamed('opId')),
    ).thenAnswer((_) async => 'new-uid');
    final loc = await pumpTestApp(
      tester: tester,
      child: const MembersScreen(teamId: teamId),
      overrides: overrides(userId: ownerId),
    );
    await tester.pump();

    await tester.tap(find.text(loc.addMemberButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'bo@example.com');
    await tester.tap(find.text(loc.teamRoleEditor).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(loc.teamRoleViewer).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(loc.addMemberSubmit));
    await tester.pumpAndSettle();

    verify(memberService.addMember(team: team, userId: ownerId, email: 'bo@example.com', role: TeamRole.viewer, opId: 'op-12345678')).called(1);
    expect(find.text(loc.memberAdded), findsOneWidget);
  });

  testWidgets('an unknown email keeps the dialog open with the localized message', (tester) async {
    when(
      memberService.addMember(team: anyNamed('team'), userId: anyNamed('userId'), email: anyNamed('email'), role: anyNamed('role'), opId: anyNamed('opId')),
    ).thenThrow(MemberEmailNotFoundException());
    final loc = await pumpTestApp(
      tester: tester,
      locale: nl,
      child: const MembersScreen(teamId: teamId),
      overrides: overrides(userId: ownerId),
    );
    await tester.pump();

    await tester.tap(find.text(loc.addMemberButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'nobody@example.com');
    await tester.tap(find.text(loc.addMemberSubmit));
    await tester.pump();
    await tester.pump();

    expect(find.descendant(of: find.byType(TnDialog), matching: find.text(loc.errorMemberEmailNotFound)), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tester.enterText(find.byType(TextFormField).first, 'somebody@example.com');
    await tester.pump();
    expect(find.text(loc.errorMemberEmailNotFound), findsNothing);
  });

  for (final locale in [en, nl]) {
    testWidgets('an unverified person keeps the dialog open with the ${locale.languageCode} message', (tester) async {
      when(
        memberService.addMember(team: anyNamed('team'), userId: anyNamed('userId'), email: anyNamed('email'), role: anyNamed('role'), opId: anyNamed('opId')),
      ).thenThrow(MemberNotVerifiedException());
      final loc = await pumpTestApp(
        tester: tester,
        locale: locale,
        child: const MembersScreen(teamId: teamId),
        overrides: overrides(userId: ownerId),
      );
      await tester.pump();

      await tester.tap(find.text(loc.addMemberButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'new@example.com');
      await tester.tap(find.text(loc.addMemberSubmit));
      await tester.pump();
      await tester.pump();

      expect(find.descendant(of: find.byType(TnDialog), matching: find.text(loc.errorMemberNotVerified)), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  testWidgets('the owner removes a member after confirming', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const MembersScreen(teamId: teamId),
      overrides: overrides(userId: ownerId),
    );
    await tester.pump();

    await tester.tap(find.byTooltip(loc.removeMemberTooltip).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(loc.removeMemberConfirm));
    await tester.pumpAndSettle();

    verify(memberService.removeMember(team: team, userId: ownerId, memberId: editorId, opId: 'op-12345678')).called(1);
    expect(find.text(loc.memberRemoved), findsOneWidget);
  });

  testWidgets('a member cannot remove others but can leave', (tester) async {
    final loc = await pumpTestApp(
      tester: tester,
      child: const MembersScreen(teamId: teamId),
      overrides: overrides(userId: viewerId),
    );
    await tester.pump();

    expect(find.byTooltip(loc.removeMemberTooltip), findsNothing);
    expect(find.text(loc.addMemberButton), findsNothing);

    await tester.tap(find.text(loc.leaveTeamButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(loc.leaveTeamConfirm));
    await tester.pumpAndSettle();

    verify(memberService.removeMember(team: team, userId: viewerId, memberId: viewerId, opId: 'op-12345678')).called(1);
    expect(find.text(routeMarker(route: RoutingNames.teams)), findsOneWidget);
  });

  testWidgets('leaving confirms and goes to the teams list, even when the team stream cuts off before the call returns', (tester) async {
    final teamStream = StreamController<Team?>.broadcast();
    addTearDown(teamStream.close);
    final call = Completer<void>();
    when(memberService.removeMember(team: team, userId: viewerId, memberId: viewerId, opId: anyNamed('opId'))).thenAnswer((_) => call.future);
    when(authService.requireUserId()).thenReturn(viewerId);
    final loc = await pumpTestApp(
      tester: tester,
      child: const MembersScreen(teamId: teamId),
      overrides: [
        authIdChangesProvider.overrideWithValue(const AsyncData(viewerId)),
        tnAuthServiceProvider.overrideWithValue(authService),
        tnMemberServiceProvider.overrideWithValue(memberService),
        teamProvider(teamId: teamId).overrideWith((ref) => teamStream.stream),
      ],
    );
    teamStream.add(team);
    await tester.pump();

    await tester.tap(find.text(loc.leaveTeamButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(loc.leaveTeamConfirm));
    await tester.pump();

    teamStream.add(null);
    await tester.pump();
    await tester.pump();
    expect(find.text(loc.teamGoneTitle), findsNothing);

    call.complete();
    await tester.pumpAndSettle();
    expect(find.text(loc.teamLeft), findsOneWidget);
    expect(find.text(routeMarker(route: RoutingNames.teams)), findsOneWidget);
  });

  testWidgets('a member removed while looking at the list sees the team as gone', (tester) async {
    final teamStream = StreamController<Team?>();
    addTearDown(teamStream.close);
    when(authService.requireUserId()).thenReturn(viewerId);
    final loc = await pumpTestApp(
      tester: tester,
      child: const MembersScreen(teamId: teamId),
      overrides: [
        authIdChangesProvider.overrideWithValue(const AsyncData(viewerId)),
        tnAuthServiceProvider.overrideWithValue(authService),
        tnMemberServiceProvider.overrideWithValue(memberService),
        teamProvider(teamId: teamId).overrideWith((ref) => teamStream.stream),
      ],
    );
    teamStream.add(team);
    await tester.pump();
    expect(find.text(loc.leaveTeamButton), findsOneWidget);

    teamStream.add(null);
    await tester.pump();
    expect(find.text(loc.teamGoneTitle), findsOneWidget);
    expect(find.text(loc.leaveTeamButton), findsNothing);
  });
}
