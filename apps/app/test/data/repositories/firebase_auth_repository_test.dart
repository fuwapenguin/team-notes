import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:team_notes/data/repositories/firebase_auth_repository.dart';
import 'package:team_notes/domain/constants/backend_errors.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';

import '../../helpers/silence_debug_print.dart';

void main() {
  late MockFirebaseAuth auth;
  late FirebaseAuthRepository repository;

  setUp(() {
    auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'u1', email: 'ada@example.com', isEmailVerified: false),
    );
    repository = FirebaseAuthRepository(firebaseAuth: auth);
  });

  group('happy path', () {
    test('signIn returns the uid and exposes the current user', () async {
      expect(await repository.signIn(email: 'ada@example.com', password: 'secret1'), 'u1');
      expect(repository.currentUserId, 'u1');
      expect(repository.currentUserEmail, 'ada@example.com');
    });

    test('signUp returns the new uid', () async {
      expect(await repository.signUp(email: 'new@example.com', password: 'secret1'), isNotEmpty);
    });

    test('deleteCurrentUser completes for the signed-in account, and does nothing when signed out', () async {
      await repository.deleteCurrentUser();
      await repository.signIn(email: 'ada@example.com', password: 'secret1');
      await expectLater(repository.deleteCurrentUser(), completes);
    });

    test('isCurrentUserEmailVerified reads the signed-in account, and is false when signed out', () async {
      expect(repository.isCurrentUserEmailVerified, isFalse);
      final verifiedAuth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'u2', email: 'bo@example.com', isEmailVerified: true),
      );
      expect(FirebaseAuthRepository(firebaseAuth: verifiedAuth).isCurrentUserEmailVerified, isTrue);
      await repository.signIn(email: 'ada@example.com', password: 'secret1');
      expect(repository.isCurrentUserEmailVerified, isFalse);
    });

    test('sendEmailVerification completes for the signed-in account', () async {
      await repository.signIn(email: 'ada@example.com', password: 'secret1');
      await expectLater(repository.sendEmailVerification(), completes);
    });

    test('verifyCurrentUser completes for a live account, and does nothing when signed out', () async {
      await expectLater(repository.verifyCurrentUser(), completes);
      await repository.signIn(email: 'ada@example.com', password: 'secret1');
      await expectLater(repository.verifyCurrentUser(), completes);
      expect(repository.currentUserId, 'u1');
    });

    test('reloadEmailVerified reports the reloaded state', () async {
      await repository.signIn(email: 'ada@example.com', password: 'secret1');
      expect(await repository.reloadEmailVerified(), isFalse);

      final verifiedAuth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'u2', email: 'bo@example.com', isEmailVerified: true),
      );
      expect(await FirebaseAuthRepository(firebaseAuth: verifiedAuth).reloadEmailVerified(), isTrue);
    });

    test('authIdChanges follows sign-in and sign-out', () async {
      final ids = <String?>[];
      final subscription = repository.authIdChanges.listen(ids.add);
      await repository.signIn(email: 'ada@example.com', password: 'secret1');
      await repository.signOut();
      await pumpEventQueue();
      await subscription.cancel();
      expect(ids, [null, 'u1', null]);
      expect(repository.currentUserId, isNull);
    });
  });

  group('failures', () {
    silenceDebugPrint();

    test('signIn maps invalid-credential to InvalidCredentialException', () async {
      whenCalling(Invocation.method(#signInWithEmailAndPassword, null)).on(auth).thenThrow(FirebaseAuthException(code: 'invalid-credential'));
      await expectLater(repository.signIn(email: 'ada@example.com', password: 'wrong'), throwsA(isA<InvalidCredentialException>()));
    });

    test('signUp maps email-already-in-use and weak-password', () async {
      whenCalling(Invocation.method(#createUserWithEmailAndPassword, null)).on(auth).thenThrow(FirebaseAuthException(code: 'email-already-in-use'));
      await expectLater(repository.signUp(email: 'ada@example.com', password: 'secret1'), throwsA(isA<EmailAlreadyInUseException>()));

      final fresh = MockFirebaseAuth();
      whenCalling(Invocation.method(#createUserWithEmailAndPassword, null)).on(fresh).thenThrow(FirebaseAuthException(code: 'weak-password'));
      await expectLater(FirebaseAuthRepository(firebaseAuth: fresh).signUp(email: 'b@example.com', password: '1'), throwsA(isA<WeakPasswordException>()));
    });

    test('an unknown auth code becomes UnexpectedException', () async {
      whenCalling(Invocation.method(#signInWithEmailAndPassword, null)).on(auth).thenThrow(FirebaseAuthException(code: 'something-new'));
      await expectLater(repository.signIn(email: 'ada@example.com', password: 'x'), throwsA(isA<UnexpectedException>()));
    });

    test('deleteCurrentUser maps requires-recent-login', () async {
      await repository.signIn(email: 'ada@example.com', password: 'secret1');
      whenCalling(Invocation.method(#delete, null)).on(auth.currentUser!).thenThrow(FirebaseAuthException(code: 'requires-recent-login'));
      await expectLater(repository.deleteCurrentUser(), throwsA(isA<RecentSignInRequiredException>()));
    });

    test('a non-Firebase failure becomes UnknownAuthException', () async {
      whenCalling(Invocation.method(#signInWithEmailAndPassword, null)).on(auth).thenThrow(Exception('plugin missing'));
      await expectLater(repository.signIn(email: 'ada@example.com', password: 'x'), throwsA(isA<UnknownAuthException>()));
    });

    test('sendEmailVerification and reloadEmailVerified need a signed-in account', () async {
      await expectLater(repository.sendEmailVerification(), throwsA(isA<UserNotAuthenticatedException>()));
      await expectLater(repository.reloadEmailVerified(), throwsA(isA<UserNotAuthenticatedException>()));
    });

    test('sendEmailVerification maps too-many-requests', () async {
      await repository.signIn(email: 'ada@example.com', password: 'secret1');
      whenCalling(Invocation.method(#sendEmailVerification, null)).on(auth.currentUser!).thenThrow(FirebaseAuthException(code: 'too-many-requests'));
      await expectLater(repository.sendEmailVerification(), throwsA(isA<TooManyRequestsException>()));
    });

    test('sendEmailVerification turns a non-Firebase failure into UnknownAuthException', () async {
      // MockUser compares by value, so a distinct user keeps the earlier test's stub from applying.
      final other = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'u4', email: 'di@example.com', isEmailVerified: false),
      );
      whenCalling(Invocation.method(#sendEmailVerification, null)).on(other.currentUser!).thenThrow(Exception('plugin missing'));
      await expectLater(FirebaseAuthRepository(firebaseAuth: other).sendEmailVerification(), throwsA(isA<UnknownAuthException>()));
    });

    test('reloadEmailVerified maps a network failure and a non-Firebase failure', () async {
      await repository.signIn(email: 'ada@example.com', password: 'secret1');
      whenCalling(Invocation.method(#reload, null)).on(auth.currentUser!).thenThrow(FirebaseAuthException(code: 'network-request-failed'));
      await expectLater(repository.reloadEmailVerified(), throwsA(isA<NetworkUnavailableException>()));

      final other = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'u3', email: 'cy@example.com'),
      );
      whenCalling(Invocation.method(#reload, null)).on(other.currentUser!).thenThrow(Exception('reload broke'));
      await expectLater(FirebaseAuthRepository(firebaseAuth: other).reloadEmailVerified(), throwsA(isA<UnknownAuthException>()));
    });

    for (final code in BackendErrors.authAccountUnavailableCodes) {
      test('verifyCurrentUser maps $code to AccountUnavailableException', () async {
        final other = MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: 'gone-$code', email: 'gone@example.com'),
        );
        whenCalling(Invocation.method(#reload, null)).on(other.currentUser!).thenThrow(FirebaseAuthException(code: code));
        await expectLater(FirebaseAuthRepository(firebaseAuth: other).verifyCurrentUser(), throwsA(isA<AccountUnavailableException>()));
      });
    }

    test('verifyCurrentUser keeps network, unknown and non-Firebase failures apart from a gone account', () async {
      final offline = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'offline', email: 'off@example.com'),
      );
      whenCalling(Invocation.method(#reload, null)).on(offline.currentUser!).thenThrow(FirebaseAuthException(code: BackendErrors.authNetworkRequestFailed));
      await expectLater(FirebaseAuthRepository(firebaseAuth: offline).verifyCurrentUser(), throwsA(isA<NetworkUnavailableException>()));

      final unknown = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'unknown', email: 'unk@example.com'),
      );
      whenCalling(Invocation.method(#reload, null)).on(unknown.currentUser!).thenThrow(FirebaseAuthException(code: 'internal-error'));
      await expectLater(FirebaseAuthRepository(firebaseAuth: unknown).verifyCurrentUser(), throwsA(isA<UnexpectedException>()));

      final broken = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'broken', email: 'br@example.com'),
      );
      whenCalling(Invocation.method(#reload, null)).on(broken.currentUser!).thenThrow(Exception('plugin missing'));
      await expectLater(FirebaseAuthRepository(firebaseAuth: broken).verifyCurrentUser(), throwsA(isA<UnknownAuthException>()));
    });

    test('reloadEmailVerified maps a gone account to AccountUnavailableException, not a wrong password', () async {
      final other = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'deleted', email: 'del@example.com'),
      );
      whenCalling(Invocation.method(#reload, null)).on(other.currentUser!).thenThrow(FirebaseAuthException(code: BackendErrors.authUserNotFound));
      await expectLater(FirebaseAuthRepository(firebaseAuth: other).reloadEmailVerified(), throwsA(isA<AccountUnavailableException>()));
    });

    test('signOut maps a network failure', () async {
      whenCalling(Invocation.method(#signOut, null)).on(auth).thenThrow(FirebaseAuthException(code: 'network-request-failed'));
      await expectLater(repository.signOut(), throwsA(isA<NetworkUnavailableException>()));
    });
  });
}
