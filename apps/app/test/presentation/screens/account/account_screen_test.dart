import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/account/tn_account_service.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/domain/account/account_deletion_result.dart';
import 'package:team_notes/domain/account/account_export.dart';
import 'package:team_notes/domain/exceptions/account_exceptions.dart';
import 'package:team_notes/domain/user/tn_user.dart';
import 'package:team_notes/presentation/routing/routing_names.dart';
import 'package:team_notes/presentation/screens/account/account_screen.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnAccountService accountService;
  late MockTnAuthService authService;

  setUp(() {
    accountService = MockTnAccountService();
    authService = MockTnAuthService();
  });

  List<Override> overrides() => [
    tnAccountServiceProvider.overrideWithValue(accountService),
    tnAuthServiceProvider.overrideWithValue(authService),
    currentUserProvider.overrideWithValue(const AsyncData(TnUser(id: 'u1', displayName: 'Ada Lovelace', email: 'ada@example.com'))),
  ];

  Future<void> confirmDelete({required WidgetTester tester, required String button, required String confirm}) async {
    await tester.ensureVisible(find.text(button));
    await tester.tap(find.text(button));
    await tester.pumpAndSettle();
    await tester.tap(find.text(confirm));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('shows the profile', (tester) async {
    await pumpTestApp(tester: tester, child: const AccountScreen(), overrides: overrides());
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('ada@example.com'), findsOneWidget);
  });

  testWidgets('cancelling the confirmation deletes nothing', (tester) async {
    final loc = await pumpTestApp(tester: tester, child: const AccountScreen(), overrides: overrides());

    await tester.ensureVisible(find.text(loc.deleteAccountButton));
    await tester.tap(find.text(loc.deleteAccountButton));
    await tester.pumpAndSettle();
    expect(find.text(loc.deleteAccountConfirmBody), findsOneWidget);
    await tester.tap(find.text(loc.cancel));
    await tester.pumpAndSettle();

    verifyNever(accountService.deleteMyAccount());
  });

  testWidgets('confirming deletes the account and says so', (tester) async {
    when(accountService.deleteMyAccount()).thenAnswer((_) async => const AccountDeletionResult(deletedTeams: 1, leftTeams: 0, anonymisedNotes: 2));
    final loc = await pumpTestApp(tester: tester, child: const AccountScreen(), overrides: overrides());

    await confirmDelete(tester: tester, button: loc.deleteAccountButton, confirm: loc.deleteAccountConfirm);

    verify(accountService.deleteMyAccount()).called(1);
    expect(find.text(loc.accountDeleted), findsOneWidget);
  });

  for (final locale in [en, nl]) {
    testWidgets('a refusal because of owned teams shows the ${locale.languageCode} message with the count', (tester) async {
      when(accountService.deleteMyAccount()).thenThrow(OwnsTeamWithMembersException(teamIds: const ['t1', 't2']));
      final loc = await pumpTestApp(tester: tester, locale: locale, child: const AccountScreen(), overrides: overrides());

      await confirmDelete(tester: tester, button: loc.deleteAccountButton, confirm: loc.deleteAccountConfirm);

      expect(find.text(loc.errorOwnsTeamWithMembers(2)), findsOneWidget);
      expect(find.text(loc.accountDeleted), findsNothing);
      expect(find.text(loc.deleteAccountButton), findsOneWidget);
    });
  }

  testWidgets('an incomplete deletion asks to try again', (tester) async {
    when(accountService.deleteMyAccount()).thenThrow(AccountDeletionIncompleteException());
    final loc = await pumpTestApp(tester: tester, child: const AccountScreen(), overrides: overrides());

    await confirmDelete(tester: tester, button: loc.deleteAccountButton, confirm: loc.deleteAccountConfirm);

    expect(find.text(loc.errorAccountDeletionIncomplete), findsOneWidget);
  });

  testWidgets('export shows the summary and the JSON', (tester) async {
    when(accountService.exportMyData()).thenAnswer(
      (_) async => AccountExport(
        data: {
          'uid': 'u1',
          'teams': [
            {'teamId': 't1'},
          ],
          'notes': <Object?>[],
        },
      ),
    );
    final loc = await pumpTestApp(tester: tester, child: const AccountScreen(), overrides: overrides());

    await tester.tap(find.text(loc.exportDataButton));
    await tester.pumpAndSettle();

    expect(find.text(loc.exportSummary(1, 0)), findsOneWidget);
    expect(find.textContaining('"teamId": "t1"'), findsOneWidget);
  });

  testWidgets('sign out calls the service', (tester) async {
    final loc = await pumpTestApp(tester: tester, child: const AccountScreen(), overrides: overrides());
    await tester.scrollUntilVisible(find.text(loc.signOut), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text(loc.signOut));
    await tester.pump();
    verify(authService.signOut()).called(1);
  });

  testWidgets('back with no page underneath goes to the teams list', (tester) async {
    await pumpTestApp(tester: tester, child: const AccountScreen(), overrides: overrides());
    expect(find.byType(BackButton), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.byType(AccountScreen), findsNothing);
    expect(find.text(routeMarker(route: RoutingNames.teams)), findsOneWidget);
  });
}
