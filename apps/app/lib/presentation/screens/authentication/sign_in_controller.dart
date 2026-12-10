import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';

part 'sign_in_controller.g.dart';

@riverpod
class SignInController extends _$SignInController {
  @override
  FutureOr<void> build() {}

  Future<void> signIn({required String email, required String password}) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() => ref.read(tnAuthServiceProvider).signIn(email: email, password: password));
    if (!ref.mounted) return;
    state = result;
  }
}
