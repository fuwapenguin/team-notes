import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/presentation/screens/authentication/sign_in_screen.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnAuthService authService;

  setUp(() => authService = MockTnAuthService());

  Future<void> enter({required WidgetTester tester, required String email, required String password}) async {
    await tester.enterText(find.byType(TextFormField).at(0), email);
    await tester.enterText(find.byType(TextFormField).at(1), password);
  }

  for (final locale in [en, nl]) {
    testWidgets('shows ${locale.languageCode} validation errors and does not call the service', (tester) async {
      final loc = await pumpTestApp(
        tester: tester,
        locale: locale,
        child: const SignInScreen(),
        overrides: [tnAuthServiceProvider.overrideWithValue(authService)],
      );

      await tester.tap(find.text(loc.signInButton).last);
      await tester.pump();
      expect(find.text(loc.fieldRequired), findsNWidgets(2));

      await enter(tester: tester, email: 'not-an-email', password: 'x');
      await tester.tap(find.text(loc.signInButton).last);
      await tester.pump();
      expect(find.text(loc.emailInvalid), findsOneWidget);

      verifyNever(authService.signIn(email: anyNamed('email'), password: anyNamed('password')));
    });
  }

  testWidgets('a valid form signs in; an existing short password is not judged locally', (tester) async {
    when(authService.signIn(email: anyNamed('email'), password: anyNamed('password'))).thenAnswer((_) async {});
    final loc = await pumpTestApp(tester: tester, child: const SignInScreen(), overrides: [tnAuthServiceProvider.overrideWithValue(authService)]);

    await enter(tester: tester, email: 'ada@example.com', password: '123');
    await tester.tap(find.text(loc.signInButton).last);
    await tester.pump();

    verify(authService.signIn(email: 'ada@example.com', password: '123')).called(1);
  });

  testWidgets('a refused sign-in shows the localized message', (tester) async {
    when(authService.signIn(email: anyNamed('email'), password: anyNamed('password'))).thenThrow(InvalidCredentialException());
    final loc = await pumpTestApp(tester: tester, locale: nl, child: const SignInScreen(), overrides: [tnAuthServiceProvider.overrideWithValue(authService)]);

    await enter(tester: tester, email: 'ada@example.com', password: 'wrong-pass');
    await tester.tap(find.text(loc.signInButton).last);
    await tester.pump();
    await tester.pump();

    expect(find.text(loc.errorInvalidCredential), findsOneWidget);
  });

  testWidgets('the eye toggles the password visibility', (tester) async {
    final loc = await pumpTestApp(tester: tester, child: const SignInScreen(), overrides: [tnAuthServiceProvider.overrideWithValue(authService)]);
    EditableText password() => tester.widget<EditableText>(find.byType(EditableText).at(1));

    expect(password().obscureText, isTrue);
    await tester.tap(find.byTooltip(loc.showPassword));
    await tester.pump();
    expect(password().obscureText, isFalse);
    expect(find.byTooltip(loc.hidePassword), findsOneWidget);
  });
}
