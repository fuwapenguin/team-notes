import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_user_repository.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/flavor_config.dart';
import 'package:team_notes/localization/app_localizations.dart';
import 'package:team_notes/presentation/screens/authentication/sign_in_screen.dart';
import 'package:team_notes/presentation/tn_app.dart';

import '../helpers/mocks.dart';

void main() {
  Future<void> pumpApp({required WidgetTester tester, FlavorConfig? config}) async {
    final flavorConfig = config ?? FlavorConfig.dev;
    final authRepository = MockAuthRepository();
    when(authRepository.authIdChanges).thenAnswer((_) => Stream.value(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          flavorConfigProvider.overrideWithValue(flavorConfig),
          authRepositoryProvider.overrideWithValue(authRepository),
          userRepositoryProvider.overrideWithValue(MockUserRepository()),
        ],
        child: const TnApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a signed-out start lands on sign-in with the app title', (tester) async {
    await pumpApp(tester: tester);

    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.text(lookupAppLocalizations(AppLocalizations.supportedLocales.first).signInTitle), findsWidgets);
  });

  for (final config in [FlavorConfig.dev, FlavorConfig.staging, FlavorConfig.prod]) {
    testWidgets('the ${config.flavor.name} flavor titles the app with its own name', (tester) async {
      await pumpApp(tester: tester, config: config);

      expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, config.appTitle);
    });
  }
}
