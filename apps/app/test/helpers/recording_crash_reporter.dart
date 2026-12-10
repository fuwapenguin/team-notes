import 'package:team_notes/data/services/analytics/crash_reporter.dart';
import 'package:team_notes/data/services/analytics/error_report_classifier.dart';

class RecordedReport {
  RecordedReport({required this.error, required this.reason, required this.severity});

  final Object error;
  final String reason;
  final ErrorSeverity severity;
}

class RecordingCrashReporter implements CrashReporter {
  final List<RecordedReport> reports = [];

  @override
  Future<void> recordError({
    required Object error,
    required StackTrace stack,
    required String reason,
    required List<Object> information,
    required ErrorSeverity severity,
  }) async {
    reports.add(RecordedReport(error: error, reason: reason, severity: severity));
  }
}
