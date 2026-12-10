enum TeamRole { owner, editor, viewer }

/// The roles an owner can hand out; there is only ever one owner.
const List<TeamRole> assignableTeamRoles = [TeamRole.editor, TeamRole.viewer];
