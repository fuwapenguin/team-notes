import 'package:flutter/foundation.dart';
import 'package:team_notes/data/services/analytics/error_report_classifier.dart';

/// Where handled errors go. Plug in Sentry or Crashlytics by implementing this; the app ships without one.
abstract class CrashReporter {
  Future<void> recordError({
    required Object error,
    required StackTrace stack,
    required String reason,
    required List<Object> information,
    required ErrorSeverity severity,
  });
}

class NoopCrashReporter implements CrashReporter {
  const NoopCrashReporter();

  @override
  Future<void> recordError({
    required Object error,
    required StackTrace stack,
    required String reason,
    required List<Object> information,
    required ErrorSeverity severity,
  }) async {}
}

class DebugPrintCrashReporter implements CrashReporter {
  const DebugPrintCrashReporter();

  @override
  Future<void> recordError({
    required Object error,
    required StackTrace stack,
    required String reason,
    required List<Object> information,
    required ErrorSeverity severity,
  }) async {
    debugPrint('Reported ${severity.name} in $reason: $error ${information.join(', ')}');
  }
}
