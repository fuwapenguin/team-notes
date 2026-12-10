import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_user_repository.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/flavor_config.dart';
import 'package:team_notes/localization/app_localizations.dart';
import 'package:team_notes/presentation/screens/authentication/sign_in_screen.dart';
import 'package:team_notes/presentation/screens/teams/teams_screen.dart';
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

  group('a stored sign-in', () {
    late StreamController<String?> authIds;
    late MockAuthRepository authRepository;

    setUp(() {
      authIds = StreamController<String?>.broadcast();
      addTearDown(authIds.close);
      authRepository = MockAuthRepository();
      when(authRepository.authIdChanges).thenAnswer((_) => authIds.stream);
      when(authRepository.isCurrentUserEmailVerified).thenReturn(true);
      when(authRepository.currentUserId).thenReturn('u1');
      when(authRepository.signOut()).thenAnswer((_) async => authIds.add(null));
    });

    Future<void> startWithStoredUser({required WidgetTester tester}) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            flavorConfigProvider.overrideWithValue(FlavorConfig.dev),
            authRepositoryProvider.overrideWithValue(authRepository),
            userRepositoryProvider.overrideWithValue(MockUserRepository()),
            userTeamsProvider.overrideWith((ref) => Stream.value(const [])),
          ],
          child: const TnApp(),
        ),
      );
      authIds.add('u1');
      await tester.pumpAndSettle();
    }

    testWidgets('of an account Firebase no longer knows is signed out to the sign-in screen', (tester) async {
      when(authRepository.verifyCurrentUser()).thenThrow(AccountUnavailableException());

      await startWithStoredUser(tester: tester);

      verify(authRepository.signOut()).called(1);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('stays signed in when the check fails offline', (tester) async {
      when(authRepository.verifyCurrentUser()).thenThrow(NetworkUnavailableException());

      await startWithStoredUser(tester: tester);

      verify(authRepository.verifyCurrentUser()).called(1);
      verifyNever(authRepository.signOut());
      expect(find.byType(TeamsScreen), findsOneWidget);
    });
  });

  for (final config in [FlavorConfig.dev, FlavorConfig.staging, FlavorConfig.prod]) {
    testWidgets('the ${config.flavor.name} flavor titles the app with its own name', (tester) async {
      await pumpApp(tester: tester, config: config);

      expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, config.appTitle);
    });
  }
}
