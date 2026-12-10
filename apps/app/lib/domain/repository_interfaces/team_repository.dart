import 'package:team_notes/domain/team/team.dart';

abstract class TeamRepository {
  Stream<List<Team>> watchTeams({required String userId});

  Stream<Team?> watchTeam({required String teamId});

  Future<String> createTeam({required String name, required String ownerId});

  Future<void> renameTeam({required String teamId, required String name});

  Future<void> deleteTeam({required String teamId});
}
