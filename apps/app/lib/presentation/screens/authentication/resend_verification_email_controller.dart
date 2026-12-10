import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';

part 'resend_verification_email_controller.g.dart';

/// The data is the number of seconds until another email may be sent; 0 means now.
@riverpod
class ResendVerificationEmailController extends _$ResendVerificationEmailController {
  static const Duration cooldown = Duration(seconds: 60);
  static const Duration _tick = Duration(seconds: 1);

  Timer? _timer;

  @override
  FutureOr<int> build() {
    ref.onDispose(() => _timer?.cancel());
    return 0;
  }

  Future<void> resend() async {
    if (state.isLoading || (state.value ?? 0) > 0) return;
    final service = ref.read(tnAuthServiceProvider);
    state = const AsyncLoading();
    final result = await AsyncValue.guard(service.sendEmailVerification);
    if (!ref.mounted) return;
    if (result case AsyncError(:final error, :final stackTrace)) {
      state = AsyncError(error, stackTrace);
      return;
    }
    _startCooldown();
  }

  void _startCooldown() {
    _timer?.cancel();
    state = AsyncData(cooldown.inSeconds);
    _timer = Timer.periodic(_tick, (timer) {
      final left = (state.value ?? 0) - 1;
      if (left <= 0) timer.cancel();
      state = AsyncData(left < 0 ? 0 : left);
    });
  }
}
