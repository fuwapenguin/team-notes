import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/data/services/member/tn_member_service.dart';
import 'package:team_notes/domain/team/team.dart';

part 'add_member_controller.g.dart';

@riverpod
class AddMemberController extends _$AddMemberController {
  String? _opId;
  String? _opRequest;

  @override
  FutureOr<void> build() {}

  /// True when the member was added. A retry of the same email and role reuses the key, so the backend runs it once.
  Future<bool> addMember({required Team team, required String email, required TeamRole role}) async {
    final service = ref.read(tnMemberServiceProvider);
    final request = '${team.id}|${email.trim().toLowerCase()}|${role.name}';
    if (_opRequest != request) {
      _opId = service.newOpId();
      _opRequest = request;
    }
    final opId = _opId!;

    state = const AsyncLoading();
    final result = await AsyncValue.guard(() {
      final userId = ref.read(tnAuthServiceProvider).requireUserId();
      return service.addMember(team: team, userId: userId, email: email, role: role, opId: opId);
    });
    if (!ref.mounted) return false;
    if (!result.hasError) {
      _opId = null;
      _opRequest = null;
    }
    state = result;
    return !result.hasError;
  }
}
