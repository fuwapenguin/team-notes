@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/presentation/screens/authentication/sign_in_screen.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';

import '../helpers/mocks.dart';
import '../helpers/test_app.dart';

void main() {
  void useFixedSize({required WidgetTester tester, required Size size}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('sign-in screen, light theme', (tester) async {
    useFixedSize(tester: tester, size: const Size(400, 720));
    await pumpTestApp(
      tester: tester,
      child: const SignInScreen(),
      overrides: [tnAuthServiceProvider.overrideWithValue(MockTnAuthService())],
    );
    await tester.pumpAndSettle();

    await expectLater(find.byType(SignInScreen), matchesGoldenFile('goldens/sign_in_screen_light.png'));
  });

  testWidgets('TnButton types, light theme', (tester) async {
    useFixedSize(tester: tester, size: const Size(320, 360));
    await pumpTestApp(
      tester: tester,
      child: Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final type in TnButtonType.values) ...[
                TnButton(text: type.name, type: type, leadingIcon: Icons.add, onPressed: () {}),
                const SizedBox(height: SpacingStyles.smallSpacing),
              ],
              TnButton(text: 'disabled', isEnabled: false, onPressed: () {}),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/tn_button_types_light.png'));
  });
}
