import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/account/tn_account_service.dart';
import 'package:team_notes/domain/account/account_export.dart';

part 'export_data_controller.g.dart';

@riverpod
class ExportDataController extends _$ExportDataController {
  @override
  FutureOr<AccountExport?> build() => null;

  /// The export, or null when it failed; the error is in [state].
  Future<AccountExport?> exportMyData() async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() => ref.read(tnAccountServiceProvider).exportMyData());
    if (!ref.mounted) return null;
    state = result;
    return result.value;
  }
}
