import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/presentation/routing/sign_up_in_progress.dart';
import 'package:team_notes/presentation/screens/authentication/sign_in_controller.dart';
import 'package:team_notes/presentation/screens/authentication/sign_up_controller.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnAuthService authService;
  late ProviderContainer container;

  setUp(() {
    authService = MockTnAuthService();
    container = ProviderContainer(overrides: [tnAuthServiceProvider.overrideWithValue(authService)]);
    addTearDown(container.dispose);
  });

  test('SignInController goes loading, then data', () async {
    when(authService.signIn(email: anyNamed('email'), password: anyNamed('password'))).thenAnswer((_) async {});
    final states = <AsyncValue<void>>[];
    container.listen(signInControllerProvider, (_, next) => states.add(next), fireImmediately: true);

    await container.read(signInControllerProvider.notifier).signIn(email: 'a@example.com', password: 'p');

    expect(states.first, isA<AsyncData<void>>());
    expect(states[1], isA<AsyncLoading<void>>());
    expect(states.last, isA<AsyncData<void>>());
  });

  test('SignInController ends in the typed error', () async {
    when(authService.signIn(email: anyNamed('email'), password: anyNamed('password'))).thenThrow(TooManyRequestsException());
    container.listen(signInControllerProvider, (_, _) {});

    await container.read(signInControllerProvider.notifier).signIn(email: 'a@example.com', password: 'p');

    expect(container.read(signInControllerProvider), isAsyncErrorOf<TooManyRequestsException>());
  });

  test('SignUpController passes the fields and ends in the typed error', () async {
    when(
      authService.signUp(displayName: anyNamed('displayName'), email: anyNamed('email'), password: anyNamed('password')),
    ).thenThrow(WeakPasswordException());
    container.listen(signUpControllerProvider, (_, _) {});

    await container.read(signUpControllerProvider.notifier).signUp(displayName: 'Ada', email: 'a@example.com', password: 'p');

    verify(authService.signUp(displayName: 'Ada', email: 'a@example.com', password: 'p')).called(1);
    expect(container.read(signUpControllerProvider), isAsyncErrorOf<WeakPasswordException>());
  });

  test('SignUpController holds the router gate only while signing up', () async {
    final gateStates = <bool>[];
    container.listen(signUpInProgressProvider, (_, next) => gateStates.add(next));
    container.listen(signUpControllerProvider, (_, _) {});
    when(
      authService.signUp(displayName: anyNamed('displayName'), email: anyNamed('email'), password: anyNamed('password')),
    ).thenAnswer((_) async => expect(container.read(signUpInProgressProvider), isTrue));

    await container.read(signUpControllerProvider.notifier).signUp(displayName: 'Ada', email: 'a@example.com', password: 'p');

    expect(gateStates, [true, false]);
    expect(container.read(signUpControllerProvider), isA<AsyncData<void>>());
  });
}
