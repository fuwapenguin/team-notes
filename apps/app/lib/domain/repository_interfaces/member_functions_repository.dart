import 'package:team_notes/domain/team/team_role.dart';

/// Membership changes go through callables: the rules let no client write `memberIds` or `roles`.
abstract class MemberFunctionsRepository {
  /// [opId] is the idempotency key of one user action; a retry of that action sends the same key.
  Future<String> addMember({required String teamId, required String email, required TeamRole role, required String opId});

  Future<void> removeMember({required String teamId, required String userId, required String opId});
}
