import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/repositories/firebase_functions/firebase_functions_account_repository.dart';
import 'package:team_notes/domain/constants/backend_errors.dart';
import 'package:team_notes/domain/constants/backend_functions.dart';
import 'package:team_notes/domain/exceptions/account_exceptions.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/silence_debug_print.dart';

void main() {
  late MockFirebaseFunctions functions;
  late MockHttpsCallable callable;
  late MockHttpsCallableResult result;
  late FirebaseFunctionsAccountRepository repository;

  setUp(() {
    functions = MockFirebaseFunctions();
    callable = MockHttpsCallable();
    result = MockHttpsCallableResult();
    when(functions.httpsCallable(any)).thenReturn(callable);
    when(callable.call<Object?>(any)).thenAnswer((_) async => result);
    repository = FirebaseFunctionsAccountRepository(functions: functions);
  });

  test('exportMyData turns the platform maps into plain JSON with string keys', () async {
    when(result.data).thenReturn(<Object?, Object?>{
      'uid': 'u1',
      'teams': [
        <Object?, Object?>{'teamId': 't1', 'role': 'owner'},
      ],
      'notes': <Object?>[],
    });

    final export = await repository.exportMyData();

    verify(functions.httpsCallable(BackendFunctions.exportMyData)).called(1);
    expect(export.teamCount, 1);
    expect(export.data['teams'], [
      {'teamId': 't1', 'role': 'owner'},
    ]);
    expect(export.toPrettyJson(), contains('"teamId": "t1"'));
  });

  test('deleteMyAccount reads the counts, defaulting missing ones to zero', () async {
    when(result.data).thenReturn({'deletedTeams': 2, 'anonymisedNotes': 5});

    final deletion = await repository.deleteMyAccount();

    verify(functions.httpsCallable(BackendFunctions.deleteMyAccount)).called(1);
    expect(deletion.deletedTeams, 2);
    expect(deletion.leftTeams, 0);
    expect(deletion.anonymisedNotes, 5);
  });

  group('failures', () {
    silenceDebugPrint();

    test('deleteMyAccount maps TN_OWNS_TEAM_WITH_MEMBERS with its team ids', () async {
      when(callable.call<Object?>(any)).thenThrow(
        FirebaseFunctionsException(
          code: 'failed-precondition',
          message: 'x',
          details: {
            BackendErrors.detailsCode: BackendErrors.ownsTeamWithMembers,
            BackendErrors.detailsTeamIds: ['t1', 't2'],
          },
        ),
      );
      await expectLater(repository.deleteMyAccount(), throwsA(isA<OwnsTeamWithMembersException>().having((e) => e.teamIds, 'teamIds', ['t1', 't2'])));
    });

    test('deleteMyAccount maps TN_ACCOUNT_DELETION_INCOMPLETE', () async {
      when(callable.call<Object?>(any)).thenThrow(
        FirebaseFunctionsException(code: 'internal', message: 'x', details: {BackendErrors.detailsCode: BackendErrors.accountDeletionIncomplete}),
      );
      await expectLater(repository.deleteMyAccount(), throwsA(isA<AccountDeletionIncompleteException>()));
    });

    test('a response that is not a map is UnexpectedException', () async {
      when(result.data).thenReturn('nope');
      await expectLater(repository.exportMyData(), throwsA(isA<UnexpectedException>()));
    });
  });
}
