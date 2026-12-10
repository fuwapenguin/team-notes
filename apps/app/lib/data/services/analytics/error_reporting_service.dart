import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/helpers/firebase_helper.dart';
import 'package:team_notes/data/services/analytics/crash_reporter.dart';
import 'package:team_notes/data/services/analytics/error_report_classifier.dart';

part 'error_reporting_service.g.dart';

@Riverpod(keepAlive: true)
CrashReporter crashReporter(Ref ref) => const DebugPrintCrashReporter();

@Riverpod(keepAlive: true)
ErrorReportingService errorReportingService(Ref ref) {
  return ErrorReportingService(crashReporter: ref.watch(crashReporterProvider));
}

/// What is recorded: the mapped type and the Firebase code only. A raw exception's message can carry an email.
class SanitizedReportException implements Exception {
  SanitizedReportException({required this.type, this.code});

  final String type;
  final String? code;

  @override
  String toString() => code == null ? type : '$type ($code)';
}

/// Best-effort non-fatal reports: never throws into the caller or replaces the typed exception it throws.
class ErrorReportingService {
  ErrorReportingService({required CrashReporter crashReporter, this._classifier = const ErrorReportClassifier()}) : _crash = crashReporter;

  factory ErrorReportingService.noop() => ErrorReportingService(crashReporter: const NoopCrashReporter());

  final CrashReporter _crash;
  final ErrorReportClassifier _classifier;

  // Once per signature per session, so a stream failing on every snapshot does not flood the reporter.
  final Set<String> _seen = <String>{};
  static const int _seenCap = 200;

  void maybeReport({required Object mappedError, required Object cause, required StackTrace stack, required String operation}) {
    final decision = _classifier.classify(mappedError: mappedError, cause: cause);
    if (!decision.shouldReport) return;
    unawaited(_send(error: cause, stack: stack, operation: operation, severity: decision.severity, mappedType: mappedError.runtimeType.toString()));
  }

  void maybeReportFirebase({required Object cause, required StackTrace stack, required String operation}) {
    final (code, details) = switch (cause) {
      FirebaseFunctionsException() => (cause.code, cause.details),
      FirebaseException() => (cause.code, null),
      _ => ('unknown', null),
    };
    final mapped = FirebaseHelper.getExceptionFromErrorCode(code: code, details: details);
    maybeReport(mappedError: mapped, cause: cause, stack: stack, operation: operation);
  }

  void report({required Object error, required StackTrace stack, required String operation}) {
    unawaited(_send(error: error, stack: stack, operation: operation, severity: ErrorSeverity.error, mappedType: error.runtimeType.toString()));
  }

  Future<void> _send({
    required Object error,
    required StackTrace stack,
    required String operation,
    required ErrorSeverity severity,
    required String mappedType,
  }) async {
    try {
      final code = switch (error) {
        FirebaseFunctionsException() => error.code,
        FirebaseException() => error.code,
        _ => null,
      };
      final key = '$operation|$mappedType|${code ?? ''}';
      if (_seen.contains(key)) return;
      if (_seen.length < _seenCap) _seen.add(key);
      await _crash.recordError(
        error: SanitizedReportException(type: mappedType, code: code),
        stack: stack,
        reason: operation,
        information: ['operation: $operation', 'severity: ${severity.name}', 'mapped_type: $mappedType', if (code != null) 'firebase_code: $code'],
        severity: severity,
      );
    } catch (e, stackTrace) {
      debugPrint('Error in ErrorReportingService._send: $e\n$stackTrace');
    }
  }
}
