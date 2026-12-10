import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/repositories/firebase_functions/firebase_functions_member_repository.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';
import 'package:team_notes/domain/repository_interfaces/member_functions_repository.dart';
import 'package:team_notes/domain/team/team.dart';
import 'package:uuid/uuid.dart';

part 'tn_member_service.g.dart';

@Riverpod(keepAlive: true)
TnMemberService tnMemberService(Ref ref) => TnMemberService(memberRepository: ref.watch(memberFunctionsRepositoryProvider));

class TnMemberService {
  TnMemberService({required this._memberRepository, String Function()? newOpId}) : _newOpId = newOpId ?? const Uuid().v4;

  final MemberFunctionsRepository _memberRepository;
  final String Function() _newOpId;

  /// A fresh idempotency key: one per user action, reused when that same action is retried.
  String newOpId() => _newOpId();

  Future<String> addMember({required Team team, required String userId, required String email, required TeamRole role, required String opId}) {
    if (!team.canManageMembers(userId: userId)) throw NotTeamOwnerException();
    if (!assignableTeamRoles.contains(role)) throw InvalidInputException();
    final trimmed = email.trim().toLowerCase();
    if (trimmed.isEmpty) throw InvalidInputException();
    return _memberRepository.addMember(teamId: team.id, email: trimmed, role: role, opId: opId);
  }

  Future<void> removeMember({required Team team, required String userId, required String memberId, required String opId}) {
    if (memberId == team.ownerId) throw CannotRemoveOwnerException();
    if (!team.canRemoveMember(userId: userId, memberId: memberId)) throw RemoveMemberNotAllowedException();
    return _memberRepository.removeMember(teamId: team.id, userId: memberId, opId: opId);
  }
}
