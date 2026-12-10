import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:team_notes/domain/exceptions/account_exceptions.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';

enum ErrorSeverity { error, warning }

class ErrorReportDecision {
  const ErrorReportDecision({required this.shouldReport, required this.severity});

  final bool shouldReport;
  final ErrorSeverity severity;

  static const ErrorReportDecision silent = ErrorReportDecision(shouldReport: false, severity: ErrorSeverity.error);
  static const ErrorReportDecision asError = ErrorReportDecision(shouldReport: true, severity: ErrorSeverity.error);
  static const ErrorReportDecision asWarning = ErrorReportDecision(shouldReport: true, severity: ErrorSeverity.warning);
}

/// Raw Firebase code first: unknown codes map to [UnexpectedException], and offline noise is not a defect.
class ErrorReportClassifier {
  const ErrorReportClassifier();

  static const Set<String> transientCodes = {'unavailable', 'deadline-exceeded', 'cancelled', 'network-request-failed'};

  static const Set<String> contentionCodes = {'aborted', 'resource-exhausted'};

  // A spike can mean a rule is wrong for a role, so it stays visible, but never as a defect.
  static const Set<String> permissionCodes = {'permission-denied'};

  ErrorReportDecision classify({required Object mappedError, required Object cause}) {
    final code = _rawCode(cause: cause);
    if (code != null) {
      if (transientCodes.contains(code)) return ErrorReportDecision.silent;
      if (contentionCodes.contains(code) || permissionCodes.contains(code)) return ErrorReportDecision.asWarning;
    }
    if (mappedError is UnexpectedException || mappedError is TeamDataInvalidException || mappedError is UnknownAuthException) {
      return ErrorReportDecision.asError;
    }
    if (mappedError is AccountDeletionIncompleteException) return ErrorReportDecision.asWarning;
    return ErrorReportDecision.silent;
  }

  String? _rawCode({required Object cause}) {
    if (cause is FirebaseFunctionsException) return cause.code;
    if (cause is FirebaseException) return cause.code;
    return null;
  }
}
