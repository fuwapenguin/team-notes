import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/presentation/routing/startup_account_check.dart';

import '../../helpers/mocks.dart';

void main() {
  late StreamController<String?> authIds;
  late MockAuthRepository authRepository;
  late MockTnAuthService authService;

  setUp(() {
    authIds = StreamController<String?>();
    addTearDown(authIds.close);
    authRepository = MockAuthRepository();
    authService = MockTnAuthService();
    when(authRepository.authIdChanges).thenAnswer((_) => authIds.stream);
  });

  ProviderContainer startApp() {
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(authRepository), tnAuthServiceProvider.overrideWithValue(authService)],
    );
    addTearDown(container.dispose);
    container.listen(startupAccountCheckProvider, (_, _) {});
    return container;
  }

  test('a restored sign-in is checked once, and later sign-ins are not checked again', () async {
    startApp();
    verifyNever(authService.signOutIfAccountUnavailable());

    authIds.add('u1');
    await pumpEventQueue();
    verify(authService.signOutIfAccountUnavailable()).called(1);

    authIds
      ..add(null)
      ..add('u2');
    await pumpEventQueue();
    verifyNever(authService.signOutIfAccountUnavailable());
  });

  test('a signed-out start checks nothing, also not the sign-in that follows', () async {
    startApp();
    authIds.add(null);
    await pumpEventQueue();
    authIds.add('u1');
    await pumpEventQueue();
    verifyNever(authService.signOutIfAccountUnavailable());
  });

  test('a sign-in already restored before the check starts is still checked', () async {
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(authRepository), tnAuthServiceProvider.overrideWithValue(authService)],
    );
    addTearDown(container.dispose);
    container.listen(authIdChangesProvider, (_, _) {});
    authIds.add('u1');
    await pumpEventQueue();
    expect(container.read(authIdChangesProvider).value, 'u1');

    container.listen(startupAccountCheckProvider, (_, _) {});
    verify(authService.signOutIfAccountUnavailable()).called(1);
  });
}
