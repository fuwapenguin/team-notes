import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/team/team.dart';

part 'rename_team_controller.g.dart';

@riverpod
class RenameTeamController extends _$RenameTeamController {
  @override
  FutureOr<void> build() {}

  /// True when the team was renamed; the error is in [state] otherwise.
  Future<bool> renameTeam({required Team team, required String name}) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() {
      final userId = ref.read(tnAuthServiceProvider).requireUserId();
      return ref.read(tnTeamServiceProvider).renameTeam(team: team, userId: userId, name: name);
    });
    if (!ref.mounted) return false;
    state = result;
    return !result.hasError;
  }
}
