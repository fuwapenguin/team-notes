import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/presentation/routing/email_verification_status.dart';

part 'verify_email_controller.g.dart';

/// The address the verification link went to; follows the sign-in state rather than caching it.
@riverpod
String? verifyEmailAddress(Ref ref) {
  ref.watch(authIdChangesProvider);
  return ref.read(tnAuthServiceProvider).currentUserEmail;
}

@riverpod
class VerifyEmailController extends _$VerifyEmailController {
  @override
  FutureOr<void> build() {}

  /// Reloads the account; once verified, the router moves on by itself.
  Future<void> confirmVerified() async {
    if (state.isLoading) return;
    final service = ref.read(tnAuthServiceProvider);
    final status = ref.read(emailVerificationStatusProvider.notifier);
    final userId = service.currentUserId;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(service.confirmEmailVerified);
    // The status provider is kept alive, so it is safe to update after this screen has gone, but only for the account that was checked.
    if (!result.hasError && userId != null && service.currentUserId == userId) status.markVerified();
    if (!ref.mounted) return;
    state = result;
  }
}
