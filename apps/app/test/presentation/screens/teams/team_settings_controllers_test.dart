import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:team_notes/presentation/screens/teams/delete_team_controller.dart';
import 'package:team_notes/presentation/screens/teams/rename_team_controller.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnTeamService teamService;
  late MockTnAuthService authService;
  late ProviderContainer container;
  final team = buildTeam();
  final soloTeam = buildTeam(roles: const {ownerId: TeamRole.owner});

  setUp(() {
    teamService = MockTnTeamService();
    authService = MockTnAuthService();
    when(authService.requireUserId()).thenReturn(ownerId);
    container = ProviderContainer(overrides: [tnTeamServiceProvider.overrideWithValue(teamService), tnAuthServiceProvider.overrideWithValue(authService)]);
    addTearDown(container.dispose);
  });

  group('RenameTeamController', () {
    setUp(() => container.listen(renameTeamControllerProvider, (_, _) {}));

    test('renames for the signed-in owner, going through loading', () async {
      final states = <AsyncValue<void>>[];
      container.listen(renameTeamControllerProvider, (_, next) => states.add(next));

      expect(await container.read(renameTeamControllerProvider.notifier).renameTeam(team: team, name: 'Ops'), isTrue);

      verify(teamService.renameTeam(team: team, userId: ownerId, name: 'Ops')).called(1);
      expect(states.first, isA<AsyncLoading<void>>());
      expect(states.last, isA<AsyncData<void>>());
    });

    test('a refused name returns false and keeps the typed error', () async {
      when(teamService.renameTeam(team: team, userId: ownerId, name: '')).thenThrow(TeamNameInvalidException());
      expect(await container.read(renameTeamControllerProvider.notifier).renameTeam(team: team, name: ''), isFalse);
      expect(container.read(renameTeamControllerProvider), isAsyncErrorOf<TeamNameInvalidException>());
    });

    test('a signed-out session never reaches the service', () async {
      when(authService.requireUserId()).thenThrow(UserNotAuthenticatedException());
      expect(await container.read(renameTeamControllerProvider.notifier).renameTeam(team: team, name: 'Ops'), isFalse);
      expect(container.read(renameTeamControllerProvider), isAsyncErrorOf<UserNotAuthenticatedException>());
      verifyNever(teamService.renameTeam(team: anyNamed('team'), userId: anyNamed('userId'), name: anyNamed('name')));
    });
  });

  group('DeleteTeamController', () {
    setUp(() => container.listen(deleteTeamControllerProvider, (_, _) {}));

    test('starts false, then holds true once the team is deleted', () async {
      expect(container.read(deleteTeamControllerProvider).value, isFalse);

      expect(await container.read(deleteTeamControllerProvider.notifier).deleteTeam(team: soloTeam), isTrue);

      verify(teamService.deleteTeam(team: soloTeam, userId: ownerId)).called(1);
      expect(container.read(deleteTeamControllerProvider).value, isTrue);
    });

    test('is loading while the delete is in flight', () async {
      final write = Completer<void>();
      when(teamService.deleteTeam(team: soloTeam, userId: ownerId)).thenAnswer((_) => write.future);

      final pending = container.read(deleteTeamControllerProvider.notifier).deleteTeam(team: soloTeam);
      expect(container.read(deleteTeamControllerProvider).isLoading, isTrue);

      write.complete();
      expect(await pending, isTrue);
    });

    test('a refusal returns false and keeps the typed error', () async {
      when(teamService.deleteTeam(team: team, userId: ownerId)).thenThrow(TeamHasOtherMembersException());
      expect(await container.read(deleteTeamControllerProvider.notifier).deleteTeam(team: team), isFalse);
      expect(container.read(deleteTeamControllerProvider), isAsyncErrorOf<TeamHasOtherMembersException>());
    });

    test('writes no state when disposed mid-flight', () async {
      final write = Completer<void>();
      when(teamService.deleteTeam(team: soloTeam, userId: ownerId)).thenAnswer((_) => write.future);
      final local = ProviderContainer(overrides: [tnTeamServiceProvider.overrideWithValue(teamService), tnAuthServiceProvider.overrideWithValue(authService)]);
      final subscription = local.listen(deleteTeamControllerProvider, (_, _) {});

      final pending = local.read(deleteTeamControllerProvider.notifier).deleteTeam(team: soloTeam);
      subscription.close();
      local.dispose();
      write.complete();

      expect(await pending, isFalse);
    });
  });
}
