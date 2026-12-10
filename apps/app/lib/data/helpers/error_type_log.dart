import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Prints the error's type, never its message: a failed cast's message quotes the value it was given.
void debugPrintErrorType({required String label, required Object error, required StackTrace stackTrace}) {
  final code = error is FirebaseException ? ' (${error.code})' : '';
  debugPrint('$label: ${error.runtimeType}$code\n$stackTrace');
}
