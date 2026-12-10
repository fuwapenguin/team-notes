import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';

part 'email_verification_status.g.dart';

/// Whether the signed-in account's email is verified, for the router. Firebase sends no event when it changes, so a confirmed check
/// reports it through [markVerified].
@Riverpod(keepAlive: true)
class EmailVerificationStatus extends _$EmailVerificationStatus {
  @override
  bool build() {
    ref.watch(authIdChangesProvider);
    return ref.read(tnAuthServiceProvider).isEmailVerified;
  }

  void markVerified() => state = true;
}
