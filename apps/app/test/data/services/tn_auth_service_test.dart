import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_user_repository.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/user/tn_user.dart';

import '../../helpers/mocks.dart';
import '../../helpers/silence_debug_print.dart';

void main() {
  late MockAuthRepository authRepository;
  late MockUserRepository userRepository;
  late TnAuthService service;

  setUp(() {
    authRepository = MockAuthRepository();
    userRepository = MockUserRepository();
    service = TnAuthService(authRepository: authRepository, userRepository: userRepository);
  });

  group('TnAuthService', () {
    test('signIn trims the email', () async {
      when(authRepository.signIn(email: anyNamed('email'), password: anyNamed('password'))).thenAnswer((_) async => 'u1');
      await service.signIn(email: '  ada@example.com ', password: 'secret1');
      verify(authRepository.signIn(email: 'ada@example.com', password: 'secret1')).called(1);
    });

    test('signUp creates the sign-in, then the profile with the email the rules compare against', () async {
      when(authRepository.signUp(email: anyNamed('email'), password: anyNamed('password'))).thenAnswer((_) async => 'u1');
      when(authRepository.currentUserEmail).thenReturn('ada@example.com');

      await service.signUp(displayName: ' Ada ', email: ' Ada@Example.com', password: 'secret1');

      verifyInOrder([
        authRepository.signUp(email: 'Ada@Example.com', password: 'secret1'),
        userRepository.createUser(userId: 'u1', displayName: 'Ada', email: 'ada@example.com'),
        authRepository.sendEmailVerification(),
      ]);
      verifyNever(authRepository.deleteCurrentUser());
    });

    test('isEmailVerified follows the repository', () {
      when(authRepository.isCurrentUserEmailVerified).thenReturn(true);
      expect(service.isEmailVerified, isTrue);
      when(authRepository.isCurrentUserEmailVerified).thenReturn(false);
      expect(service.isEmailVerified, isFalse);
    });

    test('sendEmailVerification asks the repository to send the link', () async {
      await service.sendEmailVerification();
      verify(authRepository.sendEmailVerification()).called(1);
    });

    test('confirmEmailVerified completes once the reloaded account is verified', () async {
      when(authRepository.reloadEmailVerified()).thenAnswer((_) async => true);
      await expectLater(service.confirmEmailVerified(), completes);
    });

    test('signUp lowercases the email itself when the sign-in does not report one', () async {
      when(authRepository.signUp(email: anyNamed('email'), password: anyNamed('password'))).thenAnswer((_) async => 'u1');
      when(authRepository.currentUserEmail).thenReturn(null);

      await service.signUp(displayName: 'Ada', email: 'Ada@Example.com', password: 'secret1');

      verify(userRepository.createUser(userId: 'u1', displayName: 'Ada', email: 'ada@example.com')).called(1);
    });

    test('requireUserId throws when nobody is signed in', () {
      when(authRepository.currentUserId).thenReturn(null);
      expect(service.requireUserId, throwsA(isA<UserNotAuthenticatedException>()));
      when(authRepository.currentUserId).thenReturn('u1');
      expect(service.requireUserId(), 'u1');
    });

    group('failures', () {
      silenceDebugPrint();

      test('signUp removes the new sign-in and rethrows when the profile cannot be written', () async {
        when(authRepository.signUp(email: anyNamed('email'), password: anyNamed('password'))).thenAnswer((_) async => 'u1');
        when(
          userRepository.createUser(userId: anyNamed('userId'), displayName: anyNamed('displayName'), email: anyNamed('email')),
        ).thenThrow(NetworkUnavailableException());

        await expectLater(service.signUp(displayName: 'Ada', email: 'ada@example.com', password: 'secret1'), throwsA(isA<NetworkUnavailableException>()));
        verify(authRepository.deleteCurrentUser()).called(1);
        verifyNever(authRepository.signOut());
      });

      test('signUp signs out when removing the sign-in fails, and still surfaces the profile error', () async {
        when(authRepository.signUp(email: anyNamed('email'), password: anyNamed('password'))).thenAnswer((_) async => 'u1');
        when(
          userRepository.createUser(userId: anyNamed('userId'), displayName: anyNamed('displayName'), email: anyNamed('email')),
        ).thenThrow(NetworkUnavailableException());
        when(authRepository.deleteCurrentUser()).thenThrow(RecentSignInRequiredException());
        when(authRepository.signOut()).thenThrow(UnexpectedException());

        await expectLater(service.signUp(displayName: 'Ada', email: 'ada@example.com', password: 'secret1'), throwsA(isA<NetworkUnavailableException>()));
        verify(authRepository.signOut()).called(1);
      });

      test('signUp still succeeds when the first verification email cannot be sent', () async {
        when(authRepository.signUp(email: anyNamed('email'), password: anyNamed('password'))).thenAnswer((_) async => 'u1');
        when(authRepository.sendEmailVerification()).thenThrow(TooManyRequestsException());

        await expectLater(service.signUp(displayName: 'Ada', email: 'ada@example.com', password: 'secret1'), completes);
        verify(userRepository.createUser(userId: 'u1', displayName: 'Ada', email: 'ada@example.com')).called(1);
        verifyNever(authRepository.deleteCurrentUser());
        verifyNever(authRepository.signOut());
      });

      test('signUp sends no verification email when the profile cannot be written', () async {
        when(authRepository.signUp(email: anyNamed('email'), password: anyNamed('password'))).thenAnswer((_) async => 'u1');
        when(
          userRepository.createUser(userId: anyNamed('userId'), displayName: anyNamed('displayName'), email: anyNamed('email')),
        ).thenThrow(NetworkUnavailableException());

        await expectLater(service.signUp(displayName: 'Ada', email: 'ada@example.com', password: 'secret1'), throwsA(isA<NetworkUnavailableException>()));
        verifyNever(authRepository.sendEmailVerification());
      });

      test('confirmEmailVerified throws EmailNotVerifiedException while the link is unopened', () async {
        when(authRepository.reloadEmailVerified()).thenAnswer((_) async => false);
        await expectLater(service.confirmEmailVerified(), throwsA(isA<EmailNotVerifiedException>()));
      });

      test('confirmEmailVerified and sendEmailVerification pass repository errors on', () async {
        when(authRepository.reloadEmailVerified()).thenThrow(NetworkUnavailableException());
        await expectLater(service.confirmEmailVerified(), throwsA(isA<NetworkUnavailableException>()));
        when(authRepository.sendEmailVerification()).thenThrow(TooManyRequestsException());
        await expectLater(service.sendEmailVerification(), throwsA(isA<TooManyRequestsException>()));
      });

      test('confirmEmailVerified signs out and rethrows when the account is gone', () async {
        when(authRepository.currentUserId).thenReturn('u1');
        when(authRepository.reloadEmailVerified()).thenThrow(AccountUnavailableException());
        await expectLater(service.confirmEmailVerified(), throwsA(isA<AccountUnavailableException>()));
        verify(authRepository.signOut()).called(1);
      });

      test('signOutIfAccountUnavailable signs out when the account is gone', () async {
        when(authRepository.currentUserId).thenReturn('u1');
        when(authRepository.verifyCurrentUser()).thenThrow(AccountUnavailableException());
        await service.signOutIfAccountUnavailable();
        verify(authRepository.signOut()).called(1);
      });

      test('signOutIfAccountUnavailable keeps a different account that signed in during a slow check', () async {
        var userId = 'u1';
        when(authRepository.currentUserId).thenAnswer((_) => userId);
        when(authRepository.verifyCurrentUser()).thenAnswer((_) async {
          userId = 'u2';
          throw AccountUnavailableException();
        });
        await service.signOutIfAccountUnavailable();
        verifyNever(authRepository.signOut());
      });

      test('confirmEmailVerified keeps a different account that signed in during a slow check', () async {
        var userId = 'u1';
        when(authRepository.currentUserId).thenAnswer((_) => userId);
        when(authRepository.reloadEmailVerified()).thenAnswer((_) async {
          userId = 'u2';
          throw AccountUnavailableException();
        });
        await expectLater(service.confirmEmailVerified(), throwsA(isA<AccountUnavailableException>()));
        verifyNever(authRepository.signOut());
      });

      test('signOutIfAccountUnavailable keeps the session when the account checks out', () async {
        await service.signOutIfAccountUnavailable();
        verify(authRepository.verifyCurrentUser()).called(1);
        verifyNever(authRepository.signOut());
      });

      for (final error in [NetworkUnavailableException(), UnexpectedException(), UnknownAuthException()]) {
        test('signOutIfAccountUnavailable keeps the session on ${error.runtimeType}', () async {
          when(authRepository.verifyCurrentUser()).thenThrow(error);
          await expectLater(service.signOutIfAccountUnavailable(), completes);
          verifyNever(authRepository.signOut());
        });
      }

      test('signOutIfAccountUnavailable does not throw when the sign-out itself fails', () async {
        when(authRepository.currentUserId).thenReturn('u1');
        when(authRepository.verifyCurrentUser()).thenThrow(AccountUnavailableException());
        when(authRepository.signOut()).thenThrow(NetworkUnavailableException());
        await expectLater(service.signOutIfAccountUnavailable(), completes);
        verify(authRepository.signOut()).called(1);
      });

      test('a failed sign-up creates no profile', () async {
        when(authRepository.signUp(email: anyNamed('email'), password: anyNamed('password'))).thenThrow(EmailAlreadyInUseException());
        await expectLater(service.signUp(displayName: 'Ada', email: 'ada@example.com', password: 'secret1'), throwsA(isA<EmailAlreadyInUseException>()));
        verifyNever(userRepository.createUser(userId: anyNamed('userId'), displayName: anyNamed('displayName'), email: anyNamed('email')));
      });
    });
  });

  group('currentUserProvider', () {
    test('follows the signed-in account and drops the old profile on a switch or sign-out', () async {
      final authIds = StreamController<String?>();
      final ada = StreamController<TnUser?>();
      final bo = StreamController<TnUser?>();
      addTearDown(() async {
        await authIds.close();
        await ada.close();
        await bo.close();
      });
      when(authRepository.authIdChanges).thenAnswer((_) => authIds.stream);
      when(userRepository.watchUser(userId: 'ada')).thenAnswer((_) => ada.stream);
      when(userRepository.watchUser(userId: 'bo')).thenAnswer((_) => bo.stream);

      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(authRepository), userRepositoryProvider.overrideWithValue(userRepository)],
      );
      addTearDown(container.dispose);
      final seen = <String?>[];
      container.listen(currentUserProvider, (_, next) {
        if (next case AsyncData(:final value)) seen.add(value?.id);
      });

      authIds.add('ada');
      await pumpEventQueue();
      ada.add(const TnUser(id: 'ada', displayName: 'Ada', email: 'ada@example.com'));
      await pumpEventQueue();
      authIds.add('bo');
      await pumpEventQueue();
      ada.add(const TnUser(id: 'ada', displayName: 'Stale', email: 'ada@example.com'));
      bo.add(const TnUser(id: 'bo', displayName: 'Bo', email: 'bo@example.com'));
      await pumpEventQueue();
      authIds.add(null);
      await pumpEventQueue();

      expect(seen, ['ada', 'bo', null]);
    });
  });
}
