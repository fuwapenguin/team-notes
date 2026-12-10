import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';

part 'startup_account_check.g.dart';

/// Once auth restores a stored sign-in, asks Firebase in the background whether that account still exists. A fresh sign-in was just
/// checked by Firebase itself, so only the first restored user is checked.
@Riverpod(keepAlive: true)
void startupAccountCheck(Ref ref) {
  ref.listen(authIdChangesProvider, (previous, next) {
    final restored = previous == null || !previous.hasValue;
    if (!restored || next.value == null) return;
    // Never throws, and startup must not wait on the network.
    unawaited(ref.read(tnAuthServiceProvider).signOutIfAccountUnavailable());
  }, fireImmediately: true);
}
