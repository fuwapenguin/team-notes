import 'dart:async';

import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/authentication/resend_verification_email_controller.dart';
import 'package:team_notes/presentation/screens/authentication/verify_email_screen.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnAuthService authService;

  setUp(() {
    authService = MockTnAuthService();
    when(authService.currentUserEmail).thenReturn('ada@example.com');
  });

  List<Override> overrides() => [tnAuthServiceProvider.overrideWithValue(authService), authIdChangesProvider.overrideWith((ref) => Stream.value('u1'))];

  TnButton button({required WidgetTester tester, required Key key}) => tester.widget<TnButton>(find.byKey(key));

  for (final locale in [en, nl]) {
    testWidgets('explains the ${locale.languageCode} steps with the address the link went to', (tester) async {
      final loc = await pumpTestApp(tester: tester, locale: locale, child: const VerifyEmailScreen(), overrides: overrides());
      await tester.pump();

      expect(find.text(loc.verifyEmailTitle), findsOneWidget);
      expect(find.text(loc.verifyEmailBody('ada@example.com')), findsOneWidget);
      expect(find.text(loc.verifyEmailSpamHint), findsOneWidget);
      expect(find.text(loc.verifyEmailConfirmButton), findsOneWidget);
      expect(find.text(loc.verifyEmailResendButton), findsOneWidget);
      expect(find.text(loc.verifyEmailAccountButton), findsOneWidget);
      expect(find.text(loc.signOut), findsOneWidget);
    });
  }

  testWidgets('without a known address it still explains the step', (tester) async {
    when(authService.currentUserEmail).thenReturn(null);
    final loc = await pumpTestApp(tester: tester, child: const VerifyEmailScreen(), overrides: overrides());
    await tester.pump();

    expect(find.text(loc.verifyEmailBodyNoAddress), findsOneWidget);
  });

  testWidgets('resend sends a link, confirms it, and locks the button for the cooldown', (tester) async {
    final loc = await pumpTestApp(tester: tester, child: const VerifyEmailScreen(), overrides: overrides());

    await tester.tap(find.byKey(VerifyEmailScreen.resendButtonKey));
    await tester.pump();
    await tester.pump();

    verify(authService.sendEmailVerification()).called(1);
    expect(find.text(loc.verifyEmailSent), findsOneWidget);
    final cooldown = ResendVerificationEmailController.cooldown.inSeconds;
    expect(find.text(loc.verifyEmailResendCooldown(cooldown)), findsOneWidget);
    expect(button(tester: tester, key: VerifyEmailScreen.resendButtonKey).isEnabled, isFalse);

    await tester.pump(ResendVerificationEmailController.cooldown);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text(loc.verifyEmailResendButton), findsOneWidget);
    expect(button(tester: tester, key: VerifyEmailScreen.resendButtonKey).isEnabled, isTrue);
  });

  testWidgets('a refused resend shows the localized message and keeps the button usable', (tester) async {
    when(authService.sendEmailVerification()).thenThrow(TooManyRequestsException());
    final loc = await pumpTestApp(tester: tester, locale: nl, child: const VerifyEmailScreen(), overrides: overrides());

    await tester.tap(find.byKey(VerifyEmailScreen.resendButtonKey));
    await tester.pump();
    await tester.pump();

    expect(find.text(loc.errorTooManyRequests), findsOneWidget);
    expect(find.text(loc.verifyEmailSent), findsNothing);
    expect(button(tester: tester, key: VerifyEmailScreen.resendButtonKey).isEnabled, isTrue);
  });

  testWidgets('confirming before the link was opened says so', (tester) async {
    when(authService.confirmEmailVerified()).thenThrow(EmailNotVerifiedException());
    final loc = await pumpTestApp(tester: tester, child: const VerifyEmailScreen(), overrides: overrides());

    await tester.tap(find.byKey(VerifyEmailScreen.confirmButtonKey));
    await tester.pump();
    await tester.pump();

    verify(authService.confirmEmailVerified()).called(1);
    expect(find.text(loc.errorEmailNotVerifiedYet), findsOneWidget);
  });

  testWidgets('account and data opens the account screen, where export and deletion live', (tester) async {
    await pumpTestApp(tester: tester, child: const VerifyEmailScreen(), overrides: overrides());

    await tester.tap(find.byKey(VerifyEmailScreen.accountButtonKey));
    await tester.pumpAndSettle();

    expect(find.text(routeMarker(route: RoutingNames.account)), findsOneWidget);
  });

  testWidgets('account and data is locked while a check runs', (tester) async {
    final pending = Completer<void>();
    when(authService.confirmEmailVerified()).thenAnswer((_) => pending.future);
    await pumpTestApp(tester: tester, child: const VerifyEmailScreen(), overrides: overrides());

    await tester.tap(find.byKey(VerifyEmailScreen.confirmButtonKey));
    await tester.pump();
    expect(button(tester: tester, key: VerifyEmailScreen.accountButtonKey).isEnabled, isFalse);

    pending.complete();
    await tester.pump();
    expect(button(tester: tester, key: VerifyEmailScreen.accountButtonKey).isEnabled, isTrue);
  });

  testWidgets('sign out signs out', (tester) async {
    await pumpTestApp(tester: tester, child: const VerifyEmailScreen(), overrides: overrides());

    await tester.tap(find.byKey(VerifyEmailScreen.signOutButtonKey));
    await tester.pump();

    verify(authService.signOut()).called(1);
  });
}
