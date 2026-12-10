import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:team_notes/data/repositories/firebase_firestore/firebase_firestore_team_repository.dart';
import 'package:team_notes/data/services/auth/tn_auth_service.dart';
import 'package:team_notes/domain/exceptions/member_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';
import 'package:team_notes/domain/repository_interfaces/team_repository.dart';
import 'package:team_notes/domain/team/team.dart';

part 'tn_team_service.g.dart';

@Riverpod(keepAlive: true)
TnTeamService tnTeamService(Ref ref) => TnTeamService(teamRepository: ref.watch(teamRepositoryProvider));

/// The signed-in person's teams; rebuilt on every sign-in, sign-out and account switch.
@riverpod
Stream<List<Team>> userTeams(Ref ref) async* {
  final service = ref.watch(tnTeamServiceProvider);
  final userId = await ref.watch(authIdChangesProvider.future);
  if (userId == null) {
    yield const [];
    return;
  }
  yield* service.watchTeams(userId: userId);
}

@riverpod
Stream<Team?> team(Ref ref, {required String teamId}) => ref.watch(tnTeamServiceProvider).watchTeam(teamId: teamId);

class TnTeamService {
  TnTeamService({required this._teamRepository});

  final TeamRepository _teamRepository;

  Stream<List<Team>> watchTeams({required String userId}) => _teamRepository.watchTeams(userId: userId);

  Stream<Team?> watchTeam({required String teamId}) => _teamRepository.watchTeam(teamId: teamId);

  Future<String> createTeam({required String name, required String ownerId}) {
    return _teamRepository.createTeam(
      name: _validName(name: name),
      ownerId: ownerId,
    );
  }

  Future<void> renameTeam({required Team team, required String userId, required String name}) {
    if (!team.canRenameTeam(userId: userId)) throw NotTeamOwnerException();
    return _teamRepository.renameTeam(
      teamId: team.id,
      name: _validName(name: name),
    );
  }

  /// Deletes the team and, through the backend cascade, its notes and audit log.
  Future<void> deleteTeam({required Team team, required String userId}) {
    if (!team.isOwner(userId: userId)) throw NotTeamOwnerException();
    if (!team.canDeleteTeam(userId: userId)) throw TeamHasOtherMembersException();
    return _teamRepository.deleteTeam(teamId: team.id);
  }

  String _validName({required String name}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > TeamLimits.nameMaxLength) throw TeamNameInvalidException();
    return trimmed;
  }
}
