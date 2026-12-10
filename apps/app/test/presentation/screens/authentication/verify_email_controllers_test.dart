import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/presentation/routing/email_verification_status.dart';
import 'package:team_notes/presentation/screens/authentication/resend_verification_email_controller.dart';
import 'package:team_notes/presentation/screens/authentication/verify_email_controller.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnAuthService authService;
  late StreamController<String?> authIds;

  setUp(() {
    authService = MockTnAuthService();
    authIds = StreamController<String?>.broadcast();
    addTearDown(authIds.close);
  });

  ProviderContainer buildContainer() {
    final container = ProviderContainer(
      overrides: [tnAuthServiceProvider.overrideWithValue(authService), authIdChangesProvider.overrideWith((ref) => authIds.stream)],
    );
    addTearDown(container.dispose);
    return container;
  }

  group('EmailVerificationStatus', () {
    test('reads the account state, follows a switch of account, and takes a confirmed verification', () async {
      when(authService.isEmailVerified).thenReturn(false);
      final container = buildContainer();
      final seen = <bool>[];
      container.listen(emailVerificationStatusProvider, (_, next) => seen.add(next), fireImmediately: true);

      container.read(emailVerificationStatusProvider.notifier).markVerified();
      expect(container.read(emailVerificationStatusProvider), isTrue);

      when(authService.isEmailVerified).thenReturn(false);
      authIds.add('other-uid');
      await pumpEventQueue();
      expect(container.read(emailVerificationStatusProvider), isFalse);
      expect(seen, [false, true, false]);
    });
  });

  group('verifyEmailAddressProvider', () {
    test('shows the signed-in address and re-reads it on an account switch', () async {
      when(authService.currentUserEmail).thenReturn('ada@example.com');
      final container = buildContainer();
      container.listen(verifyEmailAddressProvider, (_, _) {});
      expect(container.read(verifyEmailAddressProvider), 'ada@example.com');

      when(authService.currentUserEmail).thenReturn(null);
      authIds.add(null);
      await pumpEventQueue();
      expect(container.read(verifyEmailAddressProvider), isNull);
    });
  });

  group('VerifyEmailController', () {
    test('a verified account goes loading -> data and tells the router', () async {
      when(authService.isEmailVerified).thenReturn(false);
      when(authService.currentUserId).thenReturn('u1');
      when(authService.confirmEmailVerified()).thenAnswer((_) async {});
      final container = buildContainer();
      final states = <AsyncValue<void>>[];
      container.listen(verifyEmailControllerProvider, (_, next) => states.add(next));

      await container.read(verifyEmailControllerProvider.notifier).confirmVerified();

      expect(states.first, isA<AsyncLoading<void>>());
      expect(states.last, isA<AsyncData<void>>());
      expect(container.read(emailVerificationStatusProvider), isTrue);
    });

    test('a still-unverified account ends in EmailNotVerifiedException and stays unverified', () async {
      when(authService.isEmailVerified).thenReturn(false);
      when(authService.confirmEmailVerified()).thenThrow(EmailNotVerifiedException());
      final container = buildContainer();
      container.listen(verifyEmailControllerProvider, (_, _) {});

      await container.read(verifyEmailControllerProvider.notifier).confirmVerified();

      expect(container.read(verifyEmailControllerProvider), isAsyncErrorOf<EmailNotVerifiedException>());
      expect(container.read(emailVerificationStatusProvider), isFalse);
    });

    test('a network failure is kept for the screen', () async {
      when(authService.isEmailVerified).thenReturn(false);
      when(authService.confirmEmailVerified()).thenThrow(NetworkUnavailableException());
      final container = buildContainer();
      container.listen(verifyEmailControllerProvider, (_, _) {});

      await container.read(verifyEmailControllerProvider.notifier).confirmVerified();

      expect(container.read(verifyEmailControllerProvider), isAsyncErrorOf<NetworkUnavailableException>());
    });

    test('disposed mid-check, it writes no state but still records the verification', () async {
      when(authService.isEmailVerified).thenReturn(false);
      when(authService.currentUserId).thenReturn('u1');
      final pending = Completer<void>();
      when(authService.confirmEmailVerified()).thenAnswer((_) => pending.future);
      final container = buildContainer();
      container.listen(emailVerificationStatusProvider, (_, _) {});
      final states = <AsyncValue<void>>[];
      final subscription = container.listen(verifyEmailControllerProvider, (_, next) => states.add(next));
      final notifier = container.read(verifyEmailControllerProvider.notifier);

      final call = notifier.confirmVerified();
      subscription.close();
      await pumpEventQueue();
      pending.complete();
      await call;

      expect(container.read(emailVerificationStatusProvider), isTrue);
      expect(states, [isA<AsyncLoading<void>>()]);
    });

    for (final (label, nextUserId) in [('another account signed in', 'u2'), ('the account signed out', null)]) {
      test('$label mid-check: the verification is not recorded for the account signed in now', () async {
        when(authService.isEmailVerified).thenReturn(false);
        when(authService.currentUserId).thenReturn('u1');
        final pending = Completer<void>();
        when(authService.confirmEmailVerified()).thenAnswer((_) => pending.future);
        final container = buildContainer();
        container
          ..listen(emailVerificationStatusProvider, (_, _) {})
          ..listen(verifyEmailControllerProvider, (_, _) {});

        final call = container.read(verifyEmailControllerProvider.notifier).confirmVerified();
        when(authService.currentUserId).thenReturn(nextUserId);
        authIds.add(nextUserId);
        await pumpEventQueue();
        pending.complete();
        await call;

        expect(container.read(emailVerificationStatusProvider), isFalse);
      });
    }

    test('without a signed-in account a passing check records nothing', () async {
      when(authService.isEmailVerified).thenReturn(false);
      when(authService.confirmEmailVerified()).thenAnswer((_) async {});
      final container = buildContainer();
      container
        ..listen(emailVerificationStatusProvider, (_, _) {})
        ..listen(verifyEmailControllerProvider, (_, _) {});

      await container.read(verifyEmailControllerProvider.notifier).confirmVerified();

      expect(container.read(emailVerificationStatusProvider), isFalse);
    });
  });

  group('ResendVerificationEmailController', () {
    testWidgets('a sent link starts a cooldown that counts down to zero', (tester) async {
      final container = buildContainer();
      final states = <AsyncValue<int>>[];
      container.listen(resendVerificationEmailControllerProvider, (_, next) => states.add(next));
      final controller = container.read(resendVerificationEmailControllerProvider.notifier);

      await controller.resend();
      expect(states.first, isA<AsyncLoading<int>>());
      expect(container.read(resendVerificationEmailControllerProvider).value, ResendVerificationEmailController.cooldown.inSeconds);

      await tester.pump(const Duration(seconds: 1));
      expect(container.read(resendVerificationEmailControllerProvider).value, ResendVerificationEmailController.cooldown.inSeconds - 1);

      await tester.pump(ResendVerificationEmailController.cooldown);
      expect(container.read(resendVerificationEmailControllerProvider).value, 0);
      verify(authService.sendEmailVerification()).called(1);
    });

    testWidgets('a resend during the cooldown sends nothing', (tester) async {
      final container = buildContainer();
      container.listen(resendVerificationEmailControllerProvider, (_, _) {});
      final controller = container.read(resendVerificationEmailControllerProvider.notifier);

      await controller.resend();
      await controller.resend();
      verify(authService.sendEmailVerification()).called(1);

      await tester.pump(ResendVerificationEmailController.cooldown);
      await controller.resend();
      verify(authService.sendEmailVerification()).called(1);
      await tester.pump(ResendVerificationEmailController.cooldown);
    });

    test('a failed send keeps the error, starts no cooldown and allows a retry', () async {
      when(authService.sendEmailVerification()).thenThrow(TooManyRequestsException());
      final container = buildContainer();
      container.listen(resendVerificationEmailControllerProvider, (_, _) {});
      final controller = container.read(resendVerificationEmailControllerProvider.notifier);

      await controller.resend();
      expect(container.read(resendVerificationEmailControllerProvider), isAsyncErrorOf<TooManyRequestsException>());

      await controller.resend();
      verify(authService.sendEmailVerification()).called(2);
    });

    test('disposed mid-send, it writes no state and starts no timer', () async {
      final pending = Completer<void>();
      when(authService.sendEmailVerification()).thenAnswer((_) => pending.future);
      final container = buildContainer();
      final states = <AsyncValue<int>>[];
      final subscription = container.listen(resendVerificationEmailControllerProvider, (_, next) => states.add(next));
      final notifier = container.read(resendVerificationEmailControllerProvider.notifier);

      final call = notifier.resend();
      subscription.close();
      await pumpEventQueue();
      pending.complete();
      await call;

      expect(states, [isA<AsyncLoading<int>>()]);
    });
  });
}
