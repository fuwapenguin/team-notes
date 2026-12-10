import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:team_notes/presentation/routing/auth_redirect.dart';

void main() {
  String? redirect({required AsyncValue<String?> authId, required String location, bool emailVerified = true}) =>
      authRedirect(authId: authId, uri: Uri.parse(location), emailVerified: emailVerified);

  group('while the sign-in state loads', () {
    const loading = AsyncLoading<String?>();

    test('parks a deep link on the splash and remembers it', () {
      expect(redirect(authId: loading, location: '/teams/t1'), '/splash?from=%2Fteams%2Ft1');
    });

    test('stays on the splash', () {
      expect(redirect(authId: loading, location: '/splash'), isNull);
    });
  });

  group('signed out', () {
    const signedOut = AsyncData<String?>(null);

    test('sends a protected page to sign-in without carrying the previous user\'s page', () {
      expect(redirect(authId: signedOut, location: '/teams/t1'), '/sign-in');
      expect(redirect(authId: signedOut, location: '/account'), '/sign-in');
      expect(redirect(authId: signedOut, location: '/splash'), '/sign-in');
    });

    test('passes a deep link parked on the splash on to sign-in', () {
      expect(redirect(authId: signedOut, location: '/splash?from=%2Fteams%2Ft1'), '/sign-in?from=%2Fteams%2Ft1');
      expect(redirect(authId: signedOut, location: '/splash?from=%2F%2Fevil.example'), '/sign-in');
    });

    test('leaves sign-in and sign-up alone', () {
      expect(redirect(authId: signedOut, location: '/sign-in'), isNull);
      expect(redirect(authId: signedOut, location: '/sign-up'), isNull);
    });

    test('treats an auth stream error as signed out', () {
      expect(redirect(authId: AsyncError<String?>(Exception('x'), StackTrace.empty), location: '/teams'), '/sign-in');
    });
  });

  group('signed in', () {
    const signedIn = AsyncData<String?>('u1');

    test('moves off the auth pages and the splash to the teams list', () {
      expect(redirect(authId: signedIn, location: '/sign-in'), '/teams');
      expect(redirect(authId: signedIn, location: '/sign-up'), '/teams');
      expect(redirect(authId: signedIn, location: '/splash'), '/teams');
    });

    test('resumes the remembered deep link from the splash or from sign-in', () {
      expect(redirect(authId: signedIn, location: '/splash?from=%2Fteams%2Ft1%2Fmembers'), '/teams/t1/members');
      expect(redirect(authId: signedIn, location: '/sign-in?from=%2Fteams%2Ft1'), '/teams/t1');
    });

    test('stays on sign-up while its profile is written, then moves on', () {
      expect(authRedirect(authId: signedIn, uri: Uri.parse('/sign-up'), emailVerified: true, holdSignUp: true), isNull);
      expect(authRedirect(authId: signedIn, uri: Uri.parse('/sign-in'), emailVerified: true, holdSignUp: true), '/teams');
      expect(authRedirect(authId: signedIn, uri: Uri.parse('/sign-up'), emailVerified: true), '/teams');
    });

    test('moves off the verify screen once verified, resuming a remembered link', () {
      expect(redirect(authId: signedIn, location: '/verify-email'), '/teams');
      expect(redirect(authId: signedIn, location: '/verify-email?from=%2Fteams%2Ft1'), '/teams/t1');
      expect(redirect(authId: signedIn, location: '/splash?from=%2Fverify-email'), '/teams');
    });

    test('ignores a remembered link that leaves the app or loops', () {
      expect(redirect(authId: signedIn, location: '/splash?from=%2F%2Fevil.example'), '/teams');
      expect(redirect(authId: signedIn, location: '/splash?from=https%3A%2F%2Fevil.example'), '/teams');
      expect(redirect(authId: signedIn, location: '/splash?from=%2Fsign-in'), '/teams');
      expect(redirect(authId: signedIn, location: '/splash?from=%2F'), '/teams');
    });

    test('leaves app pages alone', () {
      expect(redirect(authId: signedIn, location: '/teams/t1'), isNull);
    });
  });

  group('signed in with an unverified email', () {
    const signedIn = AsyncData<String?>('u1');
    String? unverified({required String location}) => redirect(authId: signedIn, location: location, emailVerified: false);

    test('sends every app page except the account, auth page and the splash to the verify screen', () {
      expect(unverified(location: '/teams'), '/verify-email');
      expect(unverified(location: '/teams/t1/members'), '/verify-email');
      expect(unverified(location: '/sign-in'), '/verify-email');
      expect(unverified(location: '/sign-up'), '/verify-email');
      expect(unverified(location: '/splash'), '/verify-email');
    });

    test('leaves the account screen open, so export and deletion never wait on a verification', () {
      expect(unverified(location: '/account'), isNull);
      expect(unverified(location: '/account?from=%2Fteams'), isNull);
    });

    test('opens only the account screen itself, not a page below or beside it', () {
      expect(unverified(location: '/account/x'), '/verify-email');
      expect(unverified(location: '/accounts'), '/verify-email');
    });

    test('a signed-out visit to the account screen still goes to sign-in', () {
      expect(redirect(authId: const AsyncData<String?>(null), location: '/account', emailVerified: false), '/sign-in');
    });

    test('stays on the verify screen', () {
      expect(unverified(location: '/verify-email'), isNull);
      expect(unverified(location: '/verify-email?from=%2Fteams%2Ft1'), isNull);
    });

    test('carries a remembered deep link from the splash or sign-in, but only an in-app one', () {
      expect(unverified(location: '/splash?from=%2Fteams%2Ft1'), '/verify-email?from=%2Fteams%2Ft1');
      expect(unverified(location: '/sign-in?from=%2Fteams%2Ft1'), '/verify-email?from=%2Fteams%2Ft1');
      expect(unverified(location: '/splash?from=%2F%2Fevil.example'), '/verify-email');
      expect(unverified(location: '/splash?from=%2Fverify-email'), '/verify-email');
    });

    test('keeps sign-up open while its profile is written', () {
      expect(authRedirect(authId: signedIn, uri: Uri.parse('/sign-up'), emailVerified: false, holdSignUp: true), isNull);
      expect(authRedirect(authId: signedIn, uri: Uri.parse('/teams'), emailVerified: false, holdSignUp: true), '/verify-email');
    });

    test('a signed-out visit to the verify screen goes to sign-in without carrying it', () {
      expect(redirect(authId: const AsyncData<String?>(null), location: '/verify-email', emailVerified: false), '/sign-in');
      expect(redirect(authId: const AsyncData<String?>(null), location: '/verify-email?from=%2Fteams%2Ft1'), '/sign-in');
    });

    test('while the sign-in state loads, the verify screen is parked on the splash like any page', () {
      expect(redirect(authId: const AsyncLoading<String?>(), location: '/verify-email', emailVerified: false), '/splash?from=%2Fverify-email');
    });
  });
}
