import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/member/tn_member_service.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';
import 'package:team_notes/domain/team/team.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/mocks.dart';

void main() {
  late MockMemberFunctionsRepository repository;
  late TnMemberService service;
  final team = buildTeam();

  setUp(() {
    repository = MockMemberFunctionsRepository();
    service = TnMemberService(memberRepository: repository, newOpId: () => 'op-fixed-0001');
    when(
      repository.addMember(teamId: anyNamed('teamId'), email: anyNamed('email'), role: anyNamed('role'), opId: anyNamed('opId')),
    ).thenAnswer((_) async => 'new-uid');
  });

  test('the default opId is a UUID the backend accepts', () {
    final opId = TnMemberService(memberRepository: repository).newOpId();
    expect(RegExp(r'^[A-Za-z0-9_-]{8,128}$').hasMatch(opId), isTrue);
    expect(TnMemberService(memberRepository: repository).newOpId(), isNot(opId));
  });

  test('the owner adds a member with a normalised email and the given opId', () async {
    expect(await service.addMember(team: team, userId: ownerId, email: ' Bo@Example.com ', role: TeamRole.viewer, opId: 'op-1'), 'new-uid');
    verify(repository.addMember(teamId: teamId, email: 'bo@example.com', role: TeamRole.viewer, opId: 'op-1')).called(1);
  });

  test('only the owner adds, and never as owner or with a blank email', () {
    expect(
      () => service.addMember(team: team, userId: editorId, email: 'bo@example.com', role: TeamRole.viewer, opId: 'op-1'),
      throwsA(isA<NotTeamOwnerException>()),
    );
    expect(
      () => service.addMember(team: team, userId: ownerId, email: 'bo@example.com', role: TeamRole.owner, opId: 'op-1'),
      throwsA(isA<InvalidInputException>()),
    );
    expect(() => service.addMember(team: team, userId: ownerId, email: '  ', role: TeamRole.editor, opId: 'op-1'), throwsA(isA<InvalidInputException>()));
  });

  test('the owner removes a member and a member leaves; both send the opId', () async {
    await service.removeMember(team: team, userId: ownerId, memberId: editorId, opId: 'op-2');
    await service.removeMember(team: team, userId: viewerId, memberId: viewerId, opId: 'op-3');
    verify(repository.removeMember(teamId: teamId, userId: editorId, opId: 'op-2')).called(1);
    verify(repository.removeMember(teamId: teamId, userId: viewerId, opId: 'op-3')).called(1);
  });

  test('nobody removes the owner, and a member cannot remove another', () {
    expect(() => service.removeMember(team: team, userId: ownerId, memberId: ownerId, opId: 'op'), throwsA(isA<CannotRemoveOwnerException>()));
    expect(() => service.removeMember(team: team, userId: editorId, memberId: viewerId, opId: 'op'), throwsA(isA<RemoveMemberNotAllowedException>()));
    verifyNever(repository.removeMember(teamId: anyNamed('teamId'), userId: anyNamed('userId'), opId: anyNamed('opId')));
  });
}
