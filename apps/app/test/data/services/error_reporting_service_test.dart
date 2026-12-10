import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:team_notes/data/services/analytics/error_report_classifier.dart';
import 'package:team_notes/data/services/analytics/error_reporting_service.dart';
import 'package:team_notes/domain/constants/backend_errors.dart';
import 'package:team_notes/domain/exceptions/account_exceptions.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';

import '../../helpers/recording_crash_reporter.dart';

void main() {
  late RecordingCrashReporter reporter;
  late ErrorReportingService service;

  setUp(() {
    reporter = RecordingCrashReporter();
    service = ErrorReportingService(crashReporter: reporter);
  });

  group('ErrorReportClassifier', () {
    const classifier = ErrorReportClassifier();

    test('stays silent on transient network codes', () {
      final decision = classifier.classify(
        mappedError: NetworkUnavailableException(),
        cause: FirebaseException(plugin: 'firestore', code: 'unavailable'),
      );
      expect(decision.shouldReport, isFalse);
    });

    test('reports permission-denied as a warning', () {
      final decision = classifier.classify(
        mappedError: Exception(),
        cause: FirebaseException(plugin: 'firestore', code: 'permission-denied'),
      );
      expect(decision.shouldReport, isTrue);
      expect(decision.severity, ErrorSeverity.warning);
    });

    test('reports an unexpected error as an error and an expected domain error not at all', () {
      expect(classifier.classify(mappedError: UnexpectedException(), cause: StateError('x')).severity, ErrorSeverity.error);
      expect(classifier.classify(mappedError: AlreadyMemberException(), cause: StateError('x')).shouldReport, isFalse);
      expect(classifier.classify(mappedError: AccountDeletionIncompleteException(), cause: StateError('x')).severity, ErrorSeverity.warning);
    });
  });

  group('ErrorReportingService', () {
    test('records only the sanitized type and code, never the raw message', () async {
      final cause = FirebaseFunctionsException(code: 'internal', message: 'jane@example.com failed');
      service.maybeReportFirebase(cause: cause, stack: StackTrace.current, operation: 'addMember');
      await pumpEventQueue();

      expect(reporter.reports, hasLength(1));
      final recorded = reporter.reports.single;
      expect(recorded.reason, 'addMember');
      expect(recorded.error, isA<SanitizedReportException>());
      expect(recorded.error.toString(), isNot(contains('jane@example.com')));
      expect(recorded.error.toString(), 'UnexpectedException (internal)');
    });

    test('skips an expected TN code sent by a callable', () async {
      final cause = FirebaseFunctionsException(code: 'already-exists', message: 'x', details: {BackendErrors.detailsCode: BackendErrors.alreadyMember});
      service.maybeReportFirebase(cause: cause, stack: StackTrace.current, operation: 'addMember');
      await pumpEventQueue();
      expect(reporter.reports, isEmpty);
    });

    test('reports the same failure once per operation', () async {
      for (var i = 0; i < 3; i++) {
        service.report(error: StateError('boom'), stack: StackTrace.current, operation: 'watchTeams');
      }
      service.report(error: StateError('boom'), stack: StackTrace.current, operation: 'watchNotes');
      await pumpEventQueue();
      expect(reporter.reports.map((r) => r.reason), ['watchTeams', 'watchNotes']);
    });

    test('noop never throws', () {
      expect(() => ErrorReportingService.noop().report(error: StateError('x'), stack: StackTrace.current, operation: 'op'), returnsNormally);
    });
  });
}
