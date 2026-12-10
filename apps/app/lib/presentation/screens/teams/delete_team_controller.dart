import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';
import 'package:team_notes/domain/team/team.dart';

part 'delete_team_controller.g.dart';

/// Its value turns true once the team is deleted, so the screen can tell its own delete from a team that vanished.
@riverpod
class DeleteTeamController extends _$DeleteTeamController {
  @override
  FutureOr<bool> build() => false;

  /// True when the team was deleted; the error is in [state] otherwise.
  Future<bool> deleteTeam({required Team team}) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      final userId = ref.read(tnAuthServiceProvider).requireUserId();
      await ref.read(tnTeamServiceProvider).deleteTeam(team: team, userId: userId);
      return true;
    });
    if (!ref.mounted) return false;
    state = result;
    return !result.hasError;
  }
}
