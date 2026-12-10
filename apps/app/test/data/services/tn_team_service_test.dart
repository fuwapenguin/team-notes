import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_team_repository.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/team/team.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/mocks.dart';

void main() {
  late MockTeamRepository repository;
  late TnTeamService service;

  setUp(() {
    repository = MockTeamRepository();
    service = TnTeamService(teamRepository: repository);
  });

  test('createTeam trims the name', () async {
    when(repository.createTeam(name: anyNamed('name'), ownerId: anyNamed('ownerId'))).thenAnswer((_) async => 't1');
    expect(await service.createTeam(name: '  Ops  ', ownerId: ownerId), 't1');
    verify(repository.createTeam(name: 'Ops', ownerId: ownerId)).called(1);
  });

  test('createTeam refuses a blank name and one over the limit, and accepts exactly the limit', () async {
    when(repository.createTeam(name: anyNamed('name'), ownerId: anyNamed('ownerId'))).thenAnswer((_) async => 't1');
    expect(() => service.createTeam(name: '   ', ownerId: ownerId), throwsA(isA<TeamNameInvalidException>()));
    expect(() => service.createTeam(name: 'x' * (TeamLimits.nameMaxLength + 1), ownerId: ownerId), throwsA(isA<TeamNameInvalidException>()));
    expect(await service.createTeam(name: 'x' * TeamLimits.nameMaxLength, ownerId: ownerId), 't1');
  });

  test('userTeamsProvider is empty when signed out and lists the teams when signed in', () async {
    when(repository.watchTeams(userId: ownerId)).thenAnswer((_) => Stream.value([buildTeam()]));

    ProviderContainer containerFor(String? userId) {
      final container = ProviderContainer(
        overrides: [teamRepositoryProvider.overrideWithValue(repository), authIdChangesProvider.overrideWithValue(AsyncData(userId))],
      );
      addTearDown(container.dispose);
      return container;
    }

    final signedOut = containerFor(null);
    signedOut.listen(userTeamsProvider, (_, _) {});
    expect(await signedOut.read(userTeamsProvider.future), isEmpty);

    final signedIn = containerFor(ownerId);
    signedIn.listen(userTeamsProvider, (_, _) {});
    expect((await signedIn.read(userTeamsProvider.future)).single.id, teamId);
  });

  group('renameTeam', () {
    test('the owner renames with the trimmed name', () async {
      await service.renameTeam(team: buildTeam(), userId: ownerId, name: '  Ops crew ');
      verify(repository.renameTeam(teamId: teamId, name: 'Ops crew')).called(1);
    });

    test('refuses a non-owner and an invalid name without writing', () {
      expect(() => service.renameTeam(team: buildTeam(), userId: editorId, name: 'Mine'), throwsA(isA<NotTeamOwnerException>()));
      expect(() => service.renameTeam(team: buildTeam(), userId: ownerId, name: '  '), throwsA(isA<TeamNameInvalidException>()));
      expect(
        () => service.renameTeam(team: buildTeam(), userId: ownerId, name: 'x' * (TeamLimits.nameMaxLength + 1)),
        throwsA(isA<TeamNameInvalidException>()),
      );
      verifyNever(repository.renameTeam(teamId: anyNamed('teamId'), name: anyNamed('name')));
    });
  });

  group('deleteTeam', () {
    final soloTeam = buildTeam(roles: const {ownerId: TeamRole.owner});

    test('the owner deletes a team they are the only member of', () async {
      await service.deleteTeam(team: soloTeam, userId: ownerId);
      verify(repository.deleteTeam(teamId: teamId)).called(1);
    });

    test('refuses while other members remain, and for a non-owner, without writing', () {
      expect(() => service.deleteTeam(team: buildTeam(), userId: ownerId), throwsA(isA<TeamHasOtherMembersException>()));
      expect(() => service.deleteTeam(team: buildTeam(), userId: editorId), throwsA(isA<NotTeamOwnerException>()));
      expect(() => service.deleteTeam(team: soloTeam, userId: outsiderId), throwsA(isA<NotTeamOwnerException>()));
      verifyNever(repository.deleteTeam(teamId: anyNamed('teamId')));
    });
  });
}
