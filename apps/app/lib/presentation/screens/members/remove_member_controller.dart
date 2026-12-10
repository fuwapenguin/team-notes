import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/member/tn_member_service.dart';
import 'package:team_notes/domain/team/team.dart';

part 'remove_member_controller.g.dart';

enum MemberRemovalOutcome { removed, left }

/// Removes a member, or the signed-in person themself when they leave. Its value is what the last call did, so the screen can tell
/// its own leave from a team that vanished.
@riverpod
class RemoveMemberController extends _$RemoveMemberController {
  final Map<String, String> _opIds = {};

  @override
  FutureOr<MemberRemovalOutcome?> build() => null;

  /// True when the member is out. A retry for the same member reuses the key, so the backend runs it once.
  Future<bool> removeMember({required Team team, required String memberId}) async {
    final service = ref.read(tnMemberServiceProvider);
    final key = '${team.id}|$memberId';
    final opId = _opIds.putIfAbsent(key, service.newOpId);

    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      final userId = ref.read(tnAuthServiceProvider).requireUserId();
      await service.removeMember(team: team, userId: userId, memberId: memberId, opId: opId);
      return memberId == userId ? MemberRemovalOutcome.left : MemberRemovalOutcome.removed;
    });
    if (!ref.mounted) return false;
    if (!result.hasError) _opIds.remove(key);
    state = result;
    return !result.hasError;
  }
}
