import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/firebase/firebase_functions_provider.dart';
import 'package:team_notes/data/helpers/error_type_log.dart';
import 'package:team_notes/data/helpers/firebase_helper.dart';
import 'package:team_notes/data/services/analytics/error_reporting_service.dart';
import 'package:team_notes/domain/constants/backend_functions.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/repository_interfaces/member_functions_repository.dart';
import 'package:team_notes/domain/team/team_role.dart';

part 'firebase_functions_member_repository.g.dart';

class FirebaseFunctionsMemberRepository implements MemberFunctionsRepository {
  FirebaseFunctionsMemberRepository({required this._functions, ErrorReportingService? errorReporter})
    : _errorReporter = errorReporter ?? ErrorReportingService.noop();

  final FirebaseFunctions _functions;
  final ErrorReportingService _errorReporter;

  @override
  Future<String> addMember({required String teamId, required String email, required TeamRole role, required String opId}) async {
    final data = await _call(
      name: BackendFunctions.addMember,
      payload: <String, Object>{'teamId': teamId, 'email': email, 'role': role.name, 'opId': opId},
    );
    final uid = data['uid'];
    if (uid is! String) throw UnexpectedException();
    return uid;
  }

  @override
  Future<void> removeMember({required String teamId, required String userId, required String opId}) async {
    await _call(
      name: BackendFunctions.removeMember,
      payload: <String, Object>{'teamId': teamId, 'uid': userId, 'opId': opId},
    );
  }

  Future<Map<String, dynamic>> _call({required String name, required Map<String, Object> payload}) async {
    try {
      final result = await _functions.httpsCallable(name).call<Object?>(payload);
      final data = result.data;
      return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    } on FirebaseFunctionsException catch (e, stackTrace) {
      debugPrint('Error in $name: ${e.code}\n$stackTrace');
      _errorReporter.maybeReportFirebase(cause: e, stack: stackTrace, operation: name);
      throw FirebaseHelper.getExceptionFromErrorCode(code: e.code, details: e.details);
    } catch (e, stackTrace) {
      debugPrintErrorType(label: 'Error in $name', error: e, stackTrace: stackTrace);
      _errorReporter.report(error: e, stack: stackTrace, operation: name);
      throw UnexpectedException();
    }
  }
}

@Riverpod(keepAlive: true)
MemberFunctionsRepository memberFunctionsRepository(Ref ref) {
  return FirebaseFunctionsMemberRepository(functions: ref.watch(firebaseFunctionsProvider), errorReporter: ref.watch(errorReportingServiceProvider));
}
