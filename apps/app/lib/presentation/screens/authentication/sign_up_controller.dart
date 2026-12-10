import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/presentation/routing/sign_up_in_progress.dart';

part 'sign_up_controller.g.dart';

@riverpod
class SignUpController extends _$SignUpController {
  @override
  FutureOr<void> build() {}

  Future<void> signUp({required String displayName, required String email, required String password}) async {
    state = const AsyncLoading();
    final gate = ref.read(signUpInProgressProvider.notifier)..start();
    final result = await AsyncValue.guard(
      () => ref.read(tnAuthServiceProvider).signUp(displayName: displayName, email: email, password: password),
    );
    if (ref.mounted) state = result;
    gate.finish();
  }
}
