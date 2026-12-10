import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_user_repository.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/note/tn_note_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/localization/app_localizations.dart';
import 'package:team_notes/localization/tn_localizations_delegates.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/routing/sign_up_in_progress.dart';
import 'package:team_notes/presentation/routing/tn_router.dart';
import 'package:team_notes/presentation/screens/account/account_screen.dart';
import 'package:team_notes/presentation/screens/authentication/sign_in_screen.dart';
import 'package:team_notes/presentation/screens/authentication/sign_up_screen.dart';
import 'package:team_notes/presentation/screens/authentication/splash_screen.dart';
import 'package:team_notes/presentation/screens/authentication/verify_email_screen.dart';
import 'package:team_notes/presentation/screens/notes/note_editor_screen.dart';
import 'package:team_notes/presentation/screens/teams/teams_screen.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/mocks.dart';

void main() {
  late StreamController<String?> authIds;
  late MockAuthRepository authRepository;

  setUp(() {
    authIds = StreamController<String?>();
    addTearDown(authIds.close);
    authRepository = MockAuthRepository();
    when(authRepository.authIdChanges).thenAnswer((_) => authIds.stream);
    when(authRepository.isCurrentUserEmailVerified).thenReturn(true);
  });

  Widget routerApp() {
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepository),
        userRepositoryProvider.overrideWithValue(MockUserRepository()),
        userTeamsProvider.overrideWith((ref) => Stream.value(const [])),
        teamProvider(teamId: teamId).overrideWith((ref) => Stream.value(buildTeam())),
        teamNotesProvider(teamId: teamId).overrideWith((ref) => Stream.value([buildNote()])),
      ],
    );
    addTearDown(container.dispose);
    return UncontrolledProviderScope(
      container: container,
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          localizationsDelegates: tnLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: ref.watch(tnRouterProvider),
        ),
      ),
    );
  }

  Future<void> pumpRouter({required WidgetTester tester}) => tester.pumpWidget(routerApp());

  String locationOf(WidgetTester tester) {
    final container = ProviderScope.containerOf(tester.element(find.byType(Router<Object>)));
    return container.read(tnRouterProvider).routerDelegate.currentConfiguration.uri.toString();
  }

  group('a cold-start deep link opened while signed out', () {
    const deepLink = '/teams/$teamId/notes/note-1';

    void openAt({required WidgetTester tester}) {
      tester.binding.platformDispatcher.defaultRouteNameTestValue = deepLink;
      addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
    }

    Future<void> signInAndExpectDeepLink({required WidgetTester tester}) async {
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(Uri.parse(locationOf(tester)).queryParameters[RoutingNames.fromQueryParam], deepLink);

      authIds.add(ownerId);
      await tester.pumpAndSettle();
      expect(locationOf(tester), deepLink);
      expect(find.byType(NoteEditorScreen), findsOneWidget);
    }

    testWidgets('is resumed after sign-in when the sign-in state resolves after the first frame', (tester) async {
      openAt(tester: tester);
      await pumpRouter(tester: tester);
      await tester.pump();
      expect(find.byType(SplashScreen), findsOneWidget);

      authIds.add(null);
      await tester.pumpAndSettle();
      await signInAndExpectDeepLink(tester: tester);
    });

    testWidgets('is resumed after sign-in when the sign-in state resolves before the first frame', (tester) async {
      openAt(tester: tester);
      authIds.add(null);
      // runApp builds the first tree outside a frame; the router reports the splash location only at the end of the first frame, so
      // the signed-out state arrives in between, as it does on a web page load.
      tester.binding.attachRootWidget(tester.binding.wrapWithDefaultView(routerApp()));
      tester.binding.buildOwner!.buildScope(tester.binding.rootElement!);
      for (var turn = 0; turn < 10; turn++) {
        await Future<void>.microtask(() {});
      }
      await tester.pumpAndSettle();
      await signInAndExpectDeepLink(tester: tester);
    });
  });

  testWidgets('starts on the splash, then follows the sign-in state both ways', (tester) async {
    await pumpRouter(tester: tester);
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);

    authIds.add(null);
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);

    authIds.add('u1');
    await tester.pumpAndSettle();
    expect(find.byType(TeamsScreen), findsOneWidget);

    authIds.add(null);
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('keeps the sign-up screen while the profile is written, then opens the teams list', (tester) async {
    await pumpRouter(tester: tester);
    authIds.add(null);
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(SignInScreen)));
    container.read(tnRouterProvider).goNamed(RoutingNames.signUp.name);
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsOneWidget);

    container.read(signUpInProgressProvider.notifier).start();
    authIds.add('new-uid');
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsOneWidget);

    container.read(signUpInProgressProvider.notifier).finish();
    await tester.pumpAndSettle();
    expect(find.byType(TeamsScreen), findsOneWidget);
  });

  testWidgets('a new unverified account lands on the verify screen after sign-up, and cannot open the teams list', (tester) async {
    when(authRepository.isCurrentUserEmailVerified).thenReturn(false);
    await pumpRouter(tester: tester);
    authIds.add(null);
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(SignInScreen)));
    container.read(tnRouterProvider).goNamed(RoutingNames.signUp.name);
    await tester.pumpAndSettle();

    container.read(signUpInProgressProvider.notifier).start();
    authIds.add('new-uid');
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsOneWidget);

    container.read(signUpInProgressProvider.notifier).finish();
    await tester.pumpAndSettle();
    expect(find.byType(VerifyEmailScreen), findsOneWidget);

    container.read(tnRouterProvider).goNamed(RoutingNames.teams.name);
    await tester.pumpAndSettle();
    expect(find.byType(VerifyEmailScreen), findsOneWidget);
    expect(find.byType(TeamsScreen), findsNothing);
  });

  testWidgets('confirming a verified email on the verify screen opens the teams list', (tester) async {
    when(authRepository.isCurrentUserEmailVerified).thenReturn(false);
    when(authRepository.reloadEmailVerified()).thenAnswer((_) async => true);
    when(authRepository.currentUserId).thenReturn('u1');
    await pumpRouter(tester: tester);
    authIds.add('u1');
    await tester.pumpAndSettle();
    expect(find.byType(VerifyEmailScreen), findsOneWidget);

    await tester.tap(find.byKey(VerifyEmailScreen.confirmButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(TeamsScreen), findsOneWidget);
    verify(authRepository.reloadEmailVerified()).called(1);
  });

  testWidgets('a confirm that is still unverified stays on the verify screen', (tester) async {
    when(authRepository.isCurrentUserEmailVerified).thenReturn(false);
    when(authRepository.reloadEmailVerified()).thenAnswer((_) async => false);
    await pumpRouter(tester: tester);
    authIds.add('u1');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(VerifyEmailScreen.confirmButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(VerifyEmailScreen), findsOneWidget);
    expect(find.byType(TeamsScreen), findsNothing);
  });

  testWidgets('an unverified account can open the account screen from the verify screen and come back', (tester) async {
    when(authRepository.isCurrentUserEmailVerified).thenReturn(false);
    await pumpRouter(tester: tester);
    authIds.add('u1');
    await tester.pumpAndSettle();
    expect(find.byType(VerifyEmailScreen), findsOneWidget);

    await tester.tap(find.byKey(VerifyEmailScreen.accountButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(VerifyEmailScreen), findsOneWidget);
  });

  testWidgets('the verified state is read again for the next account after a sign-out', (tester) async {
    when(authRepository.isCurrentUserEmailVerified).thenReturn(true);
    await pumpRouter(tester: tester);
    authIds.add('verified-uid');
    await tester.pumpAndSettle();
    expect(find.byType(TeamsScreen), findsOneWidget);

    authIds.add(null);
    await tester.pumpAndSettle();
    when(authRepository.isCurrentUserEmailVerified).thenReturn(false);
    authIds.add('unverified-uid');
    await tester.pumpAndSettle();
    expect(find.byType(VerifyEmailScreen), findsOneWidget);
  });

  testWidgets('a verified account goes back from the account screen to the teams list', (tester) async {
    await pumpRouter(tester: tester);
    authIds.add('u1');
    await tester.pumpAndSettle();
    expect(find.byType(TeamsScreen), findsOneWidget);

    await tester.tap(find.byTooltip(lookupAppLocalizations(AppLocalizations.supportedLocales.first).accountTooltip));
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(TeamsScreen), findsOneWidget);
    expect(find.byType(AccountScreen), findsNothing);
  });

  testWidgets('an unverified account that went straight to the account screen goes back to the verify screen', (tester) async {
    when(authRepository.isCurrentUserEmailVerified).thenReturn(false);
    await pumpRouter(tester: tester);
    authIds.add('u1');
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(VerifyEmailScreen)));
    container.read(tnRouterProvider).goNamed(RoutingNames.account.name);
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(VerifyEmailScreen), findsOneWidget);
    expect(find.byType(TeamsScreen), findsNothing);
  });
}
