import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/user/tn_user.dart';
import 'package:team_notes/presentation/screens/authentication/sign_up_screen.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnAuthService authService;

  setUp(() => authService = MockTnAuthService());

  Future<void> fill({required WidgetTester tester, required String password, required String confirm}) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Ada');
    await tester.enterText(fields.at(1), 'ada@example.com');
    await tester.enterText(fields.at(2), password);
    await tester.enterText(fields.at(3), confirm);
  }

  testWidgets('checks the minimum length and that both passwords match', (tester) async {
    final loc = await pumpTestApp(tester: tester, child: const SignUpScreen(), overrides: [tnAuthServiceProvider.overrideWithValue(authService)]);

    await fill(tester: tester, password: '12345', confirm: '12345');
    await tester.tap(find.text(loc.signUpButton).last);
    await tester.pump();
    expect(find.text(loc.passwordTooShort(UserLimits.passwordMinLength)), findsOneWidget);

    await fill(tester: tester, password: '123456', confirm: '1234567');
    await tester.tap(find.text(loc.signUpButton).last);
    await tester.pump();
    expect(find.text(loc.passwordsDoNotMatch), findsOneWidget);

    verifyNever(authService.signUp(displayName: anyNamed('displayName'), email: anyNamed('email'), password: anyNamed('password')));
  });

  testWidgets('a valid form signs up, and a taken email shows the localized message', (tester) async {
    when(
      authService.signUp(displayName: anyNamed('displayName'), email: anyNamed('email'), password: anyNamed('password')),
    ).thenThrow(EmailAlreadyInUseException());
    final loc = await pumpTestApp(tester: tester, child: const SignUpScreen(), overrides: [tnAuthServiceProvider.overrideWithValue(authService)]);

    await fill(tester: tester, password: '123456', confirm: '123456');
    await tester.tap(find.text(loc.signUpButton).last);
    await tester.pump();
    await tester.pump();

    verify(authService.signUp(displayName: 'Ada', email: 'ada@example.com', password: '123456')).called(1);
    expect(find.text(loc.errorEmailAlreadyInUse), findsOneWidget);
  });
}
