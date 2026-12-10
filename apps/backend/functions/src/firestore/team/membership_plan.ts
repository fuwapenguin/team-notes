import {HttpsError} from "firebase-functions/v2/https";
import {ERROR_CODES} from "../../constants/tn_error_codes";
import {AssignableTeamRole, TeamDoc, TeamRole} from "../../schemas/team_schemas";

export interface MembershipChange {
  memberIds: string[];
  roles: Record<string, TeamRole>;
}

export const notTeamOwner = (): HttpsError =>
  new HttpsError(ERROR_CODES.FIREBASE_PERMISSION_DENIED, "Only the team owner can add members.", {code: ERROR_CODES.TN_NOT_TEAM_OWNER});

export const removeNotAllowed = (): HttpsError =>
  new HttpsError(ERROR_CODES.FIREBASE_PERMISSION_DENIED, "Only the owner can remove other members.", {code: ERROR_CODES.TN_REMOVE_NOT_ALLOWED});

export const withoutMember = (team: TeamDoc, uid: string): MembershipChange => ({
  memberIds: team.memberIds.filter((member) => member !== uid),
  roles: Object.fromEntries(Object.entries(team.roles).filter(([member]) => member !== uid)),
});

export function planAddMember(team: TeamDoc, callerUid: string, newUid: string, role: AssignableTeamRole): MembershipChange {
  if (team.ownerId !== callerUid) throw notTeamOwner();
  if (team.memberIds.includes(newUid)) {
    throw new HttpsError(ERROR_CODES.FIREBASE_FAILED_PRECONDITION, "This user is already a member.", {code: ERROR_CODES.TN_ALREADY_MEMBER});
  }
  return {
    memberIds: [...team.memberIds, newUid],
    roles: {...team.roles, [newUid]: role},
  };
}

export function planRemoveMember(team: TeamDoc, callerUid: string, targetUid: string): MembershipChange {
  const isOwner = team.ownerId === callerUid;
  const leavesThemself = callerUid === targetUid && team.memberIds.includes(callerUid);
  if (!isOwner && !leavesThemself) throw removeNotAllowed();
  if (targetUid === team.ownerId) {
    throw new HttpsError(ERROR_CODES.FIREBASE_FAILED_PRECONDITION, "The team owner cannot be removed.", {code: ERROR_CODES.TN_CANNOT_REMOVE_OWNER});
  }
  if (!team.memberIds.includes(targetUid)) {
    throw new HttpsError(ERROR_CODES.FIREBASE_NOT_FOUND, "This user is not a member.", {code: ERROR_CODES.TN_MEMBER_NOT_FOUND});
  }
  return withoutMember(team, targetUid);
}
