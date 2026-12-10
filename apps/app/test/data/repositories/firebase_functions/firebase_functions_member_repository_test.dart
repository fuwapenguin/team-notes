import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:team_notes/data/repositories/firebase_functions/firebase_functions_member_repository.dart';
import 'package:team_notes/domain/constants/backend_errors.dart';
import 'package:team_notes/domain/constants/backend_functions.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';
import 'package:team_notes/domain/team/team.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/silence_debug_print.dart';

void main() {
  late MockFirebaseFunctions functions;
  late MockHttpsCallable callable;
  late MockHttpsCallableResult result;
  late FirebaseFunctionsMemberRepository repository;

  setUp(() {
    functions = MockFirebaseFunctions();
    callable = MockHttpsCallable();
    result = MockHttpsCallableResult();
    when(functions.httpsCallable(any)).thenReturn(callable);
    when(callable.call<Object?>(any)).thenAnswer((_) async => result);
    repository = FirebaseFunctionsMemberRepository(functions: functions);
  });

  test('addMember calls addMember with the contract payload, opId included, and returns the uid', () async {
    when(result.data).thenReturn({'uid': 'new-uid', 'role': 'viewer'});

    final uid = await repository.addMember(teamId: 't1', email: 'bo@example.com', role: TeamRole.viewer, opId: 'op-12345678');

    expect(uid, 'new-uid');
    verify(functions.httpsCallable(BackendFunctions.addMember)).called(1);
    verify(callable.call<Object?>({'teamId': 't1', 'email': 'bo@example.com', 'role': 'viewer', 'opId': 'op-12345678'})).called(1);
  });

  test('removeMember sends uid and opId to removeMember', () async {
    when(result.data).thenReturn({'removed': 'u2'});

    await repository.removeMember(teamId: 't1', userId: 'u2', opId: 'op-12345678');

    verify(functions.httpsCallable(BackendFunctions.removeMember)).called(1);
    verify(callable.call<Object?>({'teamId': 't1', 'uid': 'u2', 'opId': 'op-12345678'})).called(1);
  });

  group('failures', () {
    silenceDebugPrint();

    Future<void> expectMapped({required String tnCode, required Matcher matcher}) async {
      when(callable.call<Object?>(any))
          .thenThrow(FirebaseFunctionsException(code: 'failed-precondition', message: 'x', details: {BackendErrors.detailsCode: tnCode}));
      await expectLater(repository.addMember(teamId: 't1', email: 'bo@example.com', role: TeamRole.editor, opId: 'op-12345678'), throwsA(matcher));
    }

    test('maps the TN codes addMember sends', () async {
      await expectMapped(tnCode: BackendErrors.userNotFound, matcher: isA<MemberEmailNotFoundException>());
      await expectMapped(tnCode: BackendErrors.alreadyMember, matcher: isA<AlreadyMemberException>());
      await expectMapped(tnCode: BackendErrors.userNotVerified, matcher: isA<MemberNotVerifiedException>());
      await expectMapped(tnCode: BackendErrors.notTeamOwner, matcher: isA<NotTeamOwnerException>());
      await expectMapped(tnCode: BackendErrors.idempotencyKeyReused, matcher: isA<OperationKeyReusedException>());
    });

    test('a response without a uid is UnexpectedException', () async {
      when(result.data).thenReturn({'role': 'editor'});
      await expectLater(
        repository.addMember(teamId: 't1', email: 'bo@example.com', role: TeamRole.editor, opId: 'op-12345678'),
        throwsA(isA<UnexpectedException>()),
      );
    });

    test('removeMember maps TN_CANNOT_REMOVE_OWNER', () async {
      when(callable.call<Object?>(any)).thenThrow(
        FirebaseFunctionsException(code: 'failed-precondition', message: 'x', details: {BackendErrors.detailsCode: BackendErrors.cannotRemoveOwner}),
      );
      await expectLater(repository.removeMember(teamId: 't1', userId: 'owner', opId: 'op-12345678'), throwsA(isA<CannotRemoveOwnerException>()));
    });
  });
}
