import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Error paths log on purpose; this keeps the test output readable. Call it inside a group.
void silenceDebugPrint() {
  late DebugPrintCallback original;
  setUp(() {
    original = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {};
  });
  tearDown(() => debugPrint = original);
}
