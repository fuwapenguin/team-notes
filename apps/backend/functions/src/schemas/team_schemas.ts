import {z} from "zod";
import {ASSIGNABLE_TEAM_ROLES, TEAM_ROLES} from "../constants/team_roles";
import {authUid, documentId, emailAddress, operationId} from "../helpers/zod_helper";

const teamRoleSchema = z.enum(TEAM_ROLES);
export type TeamRole = z.infer<typeof teamRoleSchema>;

const assignableTeamRoleSchema = z.enum(ASSIGNABLE_TEAM_ROLES);
export type AssignableTeamRole = z.infer<typeof assignableTeamRoleSchema>;

export const teamDocSchema = z.object({
  name: z.string(),
  ownerId: z.string(),
  memberIds: z.array(z.string()),
  roles: z.record(z.string(), teamRoleSchema),
});
export type TeamDoc = z.infer<typeof teamDocSchema>;

export const addMemberSchema = z.strictObject({
  teamId: documentId(),
  email: emailAddress(),
  role: assignableTeamRoleSchema,
  opId: operationId().optional(),
});

export const addMemberResultSchema = z.strictObject({uid: z.string(), role: assignableTeamRoleSchema});
export type AddMemberResult = z.infer<typeof addMemberResultSchema>;

export const removeMemberSchema = z.strictObject({
  teamId: documentId(),
  uid: authUid(),
  opId: operationId().optional(),
});

export const removeMemberResultSchema = z.strictObject({removed: z.string()});
export type RemoveMemberResult = z.infer<typeof removeMemberResultSchema>;
