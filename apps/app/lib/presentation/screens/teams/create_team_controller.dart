import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/team/tn_team_service.dart';

part 'create_team_controller.g.dart';

@riverpod
class CreateTeamController extends _$CreateTeamController {
  @override
  FutureOr<String?> build() => null;

  /// The new team's id, or null when it failed; the error is in [state].
  Future<String?> createTeam({required String name}) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() {
      final ownerId = ref.read(tnAuthServiceProvider).requireUserId();
      return ref.read(tnTeamServiceProvider).createTeam(name: name, ownerId: ownerId);
    });
    if (!ref.mounted) return null;
    state = result;
    return result.value;
  }
}
