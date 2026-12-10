import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/account/tn_account_service.dart';

part 'delete_account_controller.g.dart';

@riverpod
class DeleteAccountController extends _$DeleteAccountController {
  @override
  FutureOr<void> build() {}

  /// True when the account is gone. On success the sign-out sends the router to sign-in.
  Future<bool> deleteMyAccount() async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() => ref.read(tnAccountServiceProvider).deleteMyAccount());
    // The sign-out at the end can dispose this controller before the result arrives.
    if (!ref.mounted) return !result.hasError;
    state = result.whenData((_) {});
    return !result.hasError;
  }
}
