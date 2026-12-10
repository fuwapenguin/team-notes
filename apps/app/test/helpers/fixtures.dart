import 'package:team_notes/domain/note/note.dart';
import 'package:team_notes/domain/team/team.dart';

const String ownerId = 'owner-uid';
const String editorId = 'editor-uid';
const String viewerId = 'viewer-uid';
const String outsiderId = 'outsider-uid';
const String teamId = 'team-1';

Team buildTeam({String id = teamId, String name = 'Launch crew', Map<String, TeamRole>? roles}) {
  final memberRoles = roles ?? const {ownerId: TeamRole.owner, editorId: TeamRole.editor, viewerId: TeamRole.viewer};
  return Team(id: id, name: name, ownerId: ownerId, memberIds: memberRoles.keys.toList(), roles: memberRoles);
}

Note buildNote({String id = 'note-1', String authorId = editorId, String title = 'Agenda', String body = 'Points for Monday', DateTime? updatedAt}) {
  return Note(id: id, teamId: teamId, title: title, body: body, authorId: authorId, updatedBy: authorId, updatedAt: updatedAt);
}
