import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/firebase/firebase_functions_provider.dart';
import 'package:team_notes/data/helpers/error_type_log.dart';
import 'package:team_notes/data/helpers/firebase_helper.dart';
import 'package:team_notes/data/services/analytics/error_reporting_service.dart';
import 'package:team_notes/domain/account/account_deletion_result.dart';
import 'package:team_notes/domain/account/account_export.dart';
import 'package:team_notes/domain/constants/backend_functions.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/repository_interfaces/account_functions_repository.dart';

part 'firebase_functions_account_repository.g.dart';

class FirebaseFunctionsAccountRepository implements AccountFunctionsRepository {
  FirebaseFunctionsAccountRepository({required this._functions, ErrorReportingService? errorReporter})
    : _errorReporter = errorReporter ?? ErrorReportingService.noop();

  final FirebaseFunctions _functions;
  final ErrorReportingService _errorReporter;

  @override
  Future<AccountExport> exportMyData() async {
    final data = await _call(name: BackendFunctions.exportMyData);
    return AccountExport(data: data);
  }

  @override
  Future<AccountDeletionResult> deleteMyAccount() async {
    final data = await _call(name: BackendFunctions.deleteMyAccount);
    int count(String key) => switch (data[key]) {
      final num value => value.toInt(),
      _ => 0,
    };
    return AccountDeletionResult(deletedTeams: count('deletedTeams'), leftTeams: count('leftTeams'), anonymisedNotes: count('anonymisedNotes'));
  }

  Future<Map<String, Object?>> _call({required String name}) async {
    try {
      final result = await _functions.httpsCallable(name).call<Object?>(<String, Object>{});
      final data = result.data;
      if (data is! Map) throw UnexpectedException();
      return _plain(data: data);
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

  // The platform channel hands back `Map<Object?, Object?>` at every depth; JSON encoding needs string keys.
  static Map<String, Object?> _plain({required Map<dynamic, dynamic> data}) => {
    for (final entry in data.entries) entry.key.toString(): _plainValue(value: entry.value),
  };

  static Object? _plainValue({required Object? value}) => switch (value) {
    final Map<dynamic, dynamic> map => _plain(data: map),
    final List<dynamic> list => [for (final item in list) _plainValue(value: item)],
    _ => value,
  };
}

@Riverpod(keepAlive: true)
AccountFunctionsRepository accountFunctionsRepository(Ref ref) {
  return FirebaseFunctionsAccountRepository(functions: ref.watch(firebaseFunctionsProvider), errorReporter: ref.watch(errorReportingServiceProvider));
}
