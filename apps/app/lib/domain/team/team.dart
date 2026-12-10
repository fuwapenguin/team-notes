import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:team_notes/data/helpers/timestamp_converter.dart';
import 'package:team_notes/domain/note/note.dart';
import 'package:team_notes/domain/team/team_role.dart';

export 'package:team_notes/domain/team/team_role.dart';

part 'team.freezed.dart';
part 'team.g.dart';

@freezed
sealed class Team with _$Team {
  const factory Team({
    required String id,
    required String name,
    required String ownerId,
    required List<String> memberIds,
    required Map<String, TeamRole> roles,
    @NullableTimestampConverter() DateTime? createdAt,
  }) = _Team;

  factory Team.fromJson(Map<String, dynamic> json) => _$TeamFromJson(json);
}

/// Mirrors the Firestore rules, so the screens only offer what the rules allow. The rules stay the authority.
extension TeamPermissions on Team {
  TeamRole? roleOf({required String userId}) => roles[userId];

  bool isOwner({required String userId}) => ownerId == userId && roleOf(userId: userId) == TeamRole.owner;

  bool canWriteNotes({required String userId}) {
    final role = roleOf(userId: userId);
    return role == TeamRole.owner || role == TeamRole.editor;
  }

  bool canDeleteNote({required String userId, required Note note}) {
    final role = roleOf(userId: userId);
    return role == TeamRole.owner || (role == TeamRole.editor && note.authorId == userId);
  }

  bool canManageMembers({required String userId}) => isOwner(userId: userId);

  bool canRenameTeam({required String userId}) => isOwner(userId: userId);

  bool canDeleteTeam({required String userId}) => isOwner(userId: userId) && memberIds.length == 1;

  bool canRemoveMember({required String userId, required String memberId}) {
    if (memberId == ownerId || !memberIds.contains(memberId)) return false;
    return isOwner(userId: userId) || userId == memberId;
  }
}

abstract final class TeamLimits {
  static const int nameMaxLength = 80;
}
