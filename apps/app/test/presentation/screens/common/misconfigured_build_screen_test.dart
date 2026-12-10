import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/localization/app_localizations.dart';
import 'package:team_notes/presentation/screens/common/misconfigured_build_screen.dart';

import '../../../helpers/test_app.dart';

void main() {
  testWidgets('the misconfigured build app explains why it cannot connect, under the flavor title', (tester) async {
    await tester.pumpWidget(const MisconfiguredBuildApp(title: 'Team Notes Staging'));
    await tester.pumpAndSettle();
    final loc = lookupAppLocalizations(en);

    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, 'Team Notes Staging');
    expect(find.text(loc.misconfiguredBuildTitle), findsOneWidget);
    expect(find.text(loc.misconfiguredBuildBody), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
  });

  for (final locale in [en, nl]) {
    testWidgets('the screen is localized in ${locale.languageCode}', (tester) async {
      final loc = await pumpTestApp(tester: tester, child: const MisconfiguredBuildScreen(), locale: locale);

      expect(find.text(loc.misconfiguredBuildTitle), findsOneWidget);
      expect(find.text(loc.misconfiguredBuildBody), findsOneWidget);
    });
  }
}
