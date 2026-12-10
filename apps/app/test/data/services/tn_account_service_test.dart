import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/services/account/tn_account_service.dart';
import 'package:team_notes/domain/account/account_deletion_result.dart';
import 'package:team_notes/domain/account/account_export.dart';
import 'package:team_notes/domain/exceptions/account_exceptions.dart';

import '../../helpers/mocks.dart';

void main() {
  late MockAccountFunctionsRepository accountRepository;
  late MockAuthRepository authRepository;
  late TnAccountService service;

  setUp(() {
    accountRepository = MockAccountFunctionsRepository();
    authRepository = MockAuthRepository();
    service = TnAccountService(accountRepository: accountRepository, authRepository: authRepository);
  });

  test('exportMyData returns the backend export', () async {
    final export = AccountExport(data: {'uid': 'u1'});
    when(accountRepository.exportMyData()).thenAnswer((_) async => export);
    expect(await service.exportMyData(), same(export));
  });

  test('deleteMyAccount deletes, then signs out', () async {
    const result = AccountDeletionResult(deletedTeams: 1, leftTeams: 2, anonymisedNotes: 3);
    when(accountRepository.deleteMyAccount()).thenAnswer((_) async => result);

    expect(await service.deleteMyAccount(), same(result));
    verifyInOrder([accountRepository.deleteMyAccount(), authRepository.signOut()]);
  });

  test('a refused deletion keeps the person signed in', () async {
    when(accountRepository.deleteMyAccount()).thenThrow(OwnsTeamWithMembersException(teamIds: const ['t1']));
    await expectLater(service.deleteMyAccount(), throwsA(isA<OwnsTeamWithMembersException>()));
    verifyNever(authRepository.signOut());
  });
}
