import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/presentation/screens/teams/create_team_controller.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnTeamService teamService;
  late MockTnAuthService authService;
  late ProviderContainer container;

  setUp(() {
    teamService = MockTnTeamService();
    authService = MockTnAuthService();
    container = ProviderContainer(overrides: [tnTeamServiceProvider.overrideWithValue(teamService), tnAuthServiceProvider.overrideWithValue(authService)]);
    addTearDown(container.dispose);
    container.listen(createTeamControllerProvider, (_, _) {});
  });

  test('creates the team for the signed-in person and returns its id', () async {
    when(authService.requireUserId()).thenReturn(ownerId);
    when(teamService.createTeam(name: 'Ops', ownerId: ownerId)).thenAnswer((_) async => 't9');

    expect(await container.read(createTeamControllerProvider.notifier).createTeam(name: 'Ops'), 't9');
    expect(container.read(createTeamControllerProvider).value, 't9');
  });

  test('returns null and keeps the error when signed out', () async {
    when(authService.requireUserId()).thenThrow(UserNotAuthenticatedException());

    expect(await container.read(createTeamControllerProvider.notifier).createTeam(name: 'Ops'), isNull);
    expect(container.read(createTeamControllerProvider), isAsyncErrorOf<UserNotAuthenticatedException>());
    verifyNever(teamService.createTeam(name: anyNamed('name'), ownerId: anyNamed('ownerId')));
  });
}
