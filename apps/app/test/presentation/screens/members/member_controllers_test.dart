import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/member/tn_member_service.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/presentation/screens/members/add_member_controller.dart';
import 'package:team_notes/presentation/screens/members/remove_member_controller.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnMemberService memberService;
  late MockTnAuthService authService;
  late ProviderContainer container;
  final team = buildTeam();
  var opCounter = 0;

  setUp(() {
    opCounter = 0;
    memberService = MockTnMemberService();
    authService = MockTnAuthService();
    when(authService.requireUserId()).thenReturn(ownerId);
    when(memberService.newOpId()).thenAnswer((_) => 'op-${++opCounter}');
    container = ProviderContainer(overrides: [tnMemberServiceProvider.overrideWithValue(memberService), tnAuthServiceProvider.overrideWithValue(authService)]);
    addTearDown(container.dispose);
    container
      ..listen(addMemberControllerProvider, (_, _) {})
      ..listen(removeMemberControllerProvider, (_, _) {});
  });

  List<String> sentAddOpIds() => verify(
    memberService.addMember(
      team: anyNamed('team'),
      userId: anyNamed('userId'),
      email: anyNamed('email'),
      role: anyNamed('role'),
      opId: captureAnyNamed('opId'),
    ),
  ).captured.cast<String>();

  group('AddMemberController', () {
    AddMemberController controller() => container.read(addMemberControllerProvider.notifier);

    test('a retry of the same action reuses the opId', () async {
      when(
        memberService.addMember(team: anyNamed('team'), userId: anyNamed('userId'), email: anyNamed('email'), role: anyNamed('role'), opId: anyNamed('opId')),
      ).thenThrow(NetworkUnavailableException());

      expect(await controller().addMember(team: team, email: 'bo@example.com', role: TeamRole.editor), isFalse);
      expect(container.read(addMemberControllerProvider), isAsyncErrorOf<NetworkUnavailableException>());
      expect(await controller().addMember(team: team, email: ' BO@example.com', role: TeamRole.editor), isFalse);

      expect(sentAddOpIds(), ['op-1', 'op-1']);
    });

    test('a different email or role is a new action with a new opId', () async {
      when(
        memberService.addMember(team: anyNamed('team'), userId: anyNamed('userId'), email: anyNamed('email'), role: anyNamed('role'), opId: anyNamed('opId')),
      ).thenThrow(AlreadyMemberException());

      await controller().addMember(team: team, email: 'bo@example.com', role: TeamRole.editor);
      await controller().addMember(team: team, email: 'bo@example.com', role: TeamRole.viewer);
      await controller().addMember(team: team, email: 'cy@example.com', role: TeamRole.viewer);

      expect(sentAddOpIds(), ['op-1', 'op-2', 'op-3']);
    });

    test('an unverified person ends in MemberNotVerifiedException, and a retry keeps the opId', () async {
      when(
        memberService.addMember(team: anyNamed('team'), userId: anyNamed('userId'), email: anyNamed('email'), role: anyNamed('role'), opId: anyNamed('opId')),
      ).thenThrow(MemberNotVerifiedException());

      expect(await controller().addMember(team: team, email: 'new@example.com', role: TeamRole.editor), isFalse);
      expect(container.read(addMemberControllerProvider), isAsyncErrorOf<MemberNotVerifiedException>());
      expect(await controller().addMember(team: team, email: 'new@example.com', role: TeamRole.editor), isFalse);

      expect(sentAddOpIds(), ['op-1', 'op-1']);
    });

    test('after a success the next add gets a fresh opId', () async {
      when(
        memberService.addMember(team: anyNamed('team'), userId: anyNamed('userId'), email: anyNamed('email'), role: anyNamed('role'), opId: anyNamed('opId')),
      ).thenAnswer((_) async => 'uid');

      expect(await controller().addMember(team: team, email: 'bo@example.com', role: TeamRole.editor), isTrue);
      expect(await controller().addMember(team: team, email: 'bo@example.com', role: TeamRole.editor), isTrue);

      expect(sentAddOpIds(), ['op-1', 'op-2']);
      expect(container.read(addMemberControllerProvider), isA<AsyncData<void>>());
    });
  });

  group('RemoveMemberController', () {
    RemoveMemberController controller() => container.read(removeMemberControllerProvider.notifier);

    List<String> sentRemoveOpIds() => verify(
      memberService.removeMember(team: anyNamed('team'), userId: anyNamed('userId'), memberId: anyNamed('memberId'), opId: captureAnyNamed('opId')),
    ).captured.cast<String>();

    test('a retry for the same member reuses the opId; another member gets its own', () async {
      when(
        memberService.removeMember(team: anyNamed('team'), userId: anyNamed('userId'), memberId: anyNamed('memberId'), opId: anyNamed('opId')),
      ).thenThrow(NetworkUnavailableException());

      await controller().removeMember(team: team, memberId: editorId);
      await controller().removeMember(team: team, memberId: editorId);
      await controller().removeMember(team: team, memberId: viewerId);

      expect(sentRemoveOpIds(), ['op-1', 'op-1', 'op-2']);
      expect(container.read(removeMemberControllerProvider), isAsyncErrorOf<NetworkUnavailableException>());
    });

    test('a success clears the key', () async {
      expect(await controller().removeMember(team: team, memberId: editorId), isTrue);
      expect(await controller().removeMember(team: team, memberId: editorId), isTrue);
      expect(sentRemoveOpIds(), ['op-1', 'op-2']);
    });
  });
}
