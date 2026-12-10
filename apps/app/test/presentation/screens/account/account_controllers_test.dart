import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/account/tn_account_service.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/domain/account/account_deletion_result.dart';
import 'package:team_notes/domain/account/account_export.dart';
import 'package:team_notes/domain/exceptions/account_exceptions.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/presentation/screens/account/delete_account_controller.dart';
import 'package:team_notes/presentation/screens/account/export_data_controller.dart';
import 'package:team_notes/presentation/screens/account/sign_out_controller.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_app.dart';

void main() {
  late MockTnAccountService accountService;
  late MockTnAuthService authService;
  late ProviderContainer container;

  setUp(() {
    accountService = MockTnAccountService();
    authService = MockTnAuthService();
    container = ProviderContainer(
      overrides: [tnAccountServiceProvider.overrideWithValue(accountService), tnAuthServiceProvider.overrideWithValue(authService)],
    );
    addTearDown(container.dispose);
    container
      ..listen(exportDataControllerProvider, (_, _) {})
      ..listen(deleteAccountControllerProvider, (_, _) {})
      ..listen(signOutControllerProvider, (_, _) {});
  });

  test('ExportDataController holds the export, or null and the error', () async {
    final export = AccountExport(data: const {'uid': 'u1'});
    when(accountService.exportMyData()).thenAnswer((_) async => export);
    expect(await container.read(exportDataControllerProvider.notifier).exportMyData(), same(export));
    expect(container.read(exportDataControllerProvider).value, same(export));

    when(accountService.exportMyData()).thenThrow(NetworkUnavailableException());
    expect(await container.read(exportDataControllerProvider.notifier).exportMyData(), isNull);
    expect(container.read(exportDataControllerProvider), isAsyncErrorOf<NetworkUnavailableException>());
  });

  test('DeleteAccountController reports success and keeps a refusal as a typed error', () async {
    when(accountService.deleteMyAccount()).thenAnswer((_) async => const AccountDeletionResult(deletedTeams: 0, leftTeams: 1, anonymisedNotes: 0));
    expect(await container.read(deleteAccountControllerProvider.notifier).deleteMyAccount(), isTrue);
    expect(container.read(deleteAccountControllerProvider), isA<AsyncData<void>>());

    when(accountService.deleteMyAccount()).thenThrow(OwnsTeamWithMembersException(teamIds: const ['t1']));
    expect(await container.read(deleteAccountControllerProvider.notifier).deleteMyAccount(), isFalse);
    expect(container.read(deleteAccountControllerProvider), isAsyncErrorOf<OwnsTeamWithMembersException>());
  });

  test('SignOutController surfaces a failed sign-out', () async {
    when(authService.signOut()).thenThrow(NetworkUnavailableException());
    await container.read(signOutControllerProvider.notifier).signOut();
    expect(container.read(signOutControllerProvider), isAsyncErrorOf<NetworkUnavailableException>());
  });
}
