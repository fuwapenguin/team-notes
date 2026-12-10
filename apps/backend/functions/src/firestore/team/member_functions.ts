import {getAuth, UserRecord} from "firebase-admin/auth";
import {logger} from "firebase-functions/v2";
import {HttpsError, onCall} from "firebase-functions/v2/https";
import {AUDIT_ACTIONS} from "../../constants/audit_catalog";
import {CALLABLE_OPTS} from "../../constants/callable_options";
import {COLLECTIONS} from "../../constants/firestore_collections";
import {ERROR_CODES} from "../../constants/tn_error_codes";
import {authErrorCode, requireAuth} from "../../helpers/auth_helper";
import {idempotencyKeyRef, idempotentResultFrom, readIdempotentResult, requestFingerprint, writeIdempotentResult} from "../../helpers/idempotency";
import {validateData} from "../../helpers/zod_helper";
import {
  AddMemberResult,
  addMemberResultSchema,
  addMemberSchema,
  RemoveMemberResult,
  removeMemberResultSchema,
  removeMemberSchema,
} from "../../schemas/team_schemas";
import {getDb} from "../db";
import {auditDoc, newAuditRef} from "../logs/audit_emit";
import {notTeamOwner, planAddMember, planRemoveMember, removeNotAllowed} from "./membership_plan";
import {parseTeamDoc} from "./team_doc";

function userNotFound(teamId: string): HttpsError {
  logger.info("add_member_user_not_found", {teamId});
  return new HttpsError(ERROR_CODES.FIREBASE_NOT_FOUND, "No user with this email.", {code: ERROR_CODES.TN_USER_NOT_FOUND});
}

async function verifiedUidForEmail(email: string, teamId: string): Promise<string> {
  let user: UserRecord;
  try {
    user = await getAuth().getUserByEmail(email);
  } catch (error: unknown) {
    const errorCode = authErrorCode(error);
    if (errorCode === "auth/user-not-found") throw userNotFound(teamId);
    logger.error("add_member_lookup_failed", {teamId, errorCode});
    throw new HttpsError(ERROR_CODES.FIREBASE_INTERNAL, "The user could not be looked up.", {code: ERROR_CODES.TN_AUTH_LOOKUP_FAILED});
  }
  if (!user.emailVerified) {
    logger.info("add_member_user_not_verified", {teamId});
    throw new HttpsError(ERROR_CODES.FIREBASE_FAILED_PRECONDITION, "This user has not verified their email address yet.", {
      code: ERROR_CODES.TN_USER_NOT_VERIFIED,
    });
  }
  return user.uid;
}

export const addMember = onCall(CALLABLE_OPTS, async (request): Promise<AddMemberResult> => {
  const callerUid = requireAuth(request);
  const {opId, ...input} = validateData(addMemberSchema, request.data);
  const db = getDb();
  const teamRef = db.collection(COLLECTIONS.TEAMS).doc(input.teamId);
  const keyRef = opId === undefined ? null : idempotencyKeyRef(db, "addMember", callerUid, opId);
  const fingerprint = requestFingerprint(input);

  // A retry replays the first result even if the target's account has changed since.
  const earlier = keyRef === null ? null : idempotentResultFrom(await keyRef.get(), callerUid, fingerprint, addMemberResultSchema);
  if (earlier !== null) return earlier;

  // Owner check before the email lookup, so a non-owner cannot probe which addresses have an account.
  const teamSnap = await teamRef.get();
  if (!teamSnap.exists || parseTeamDoc(input.teamId, teamSnap.data()).ownerId !== callerUid) throw notTeamOwner();

  const newUid = await verifiedUidForEmail(input.email, input.teamId);

  const result = await db.runTransaction(async (tx) => {
    const replay = keyRef === null ? null : await readIdempotentResult(tx, keyRef, callerUid, fingerprint, addMemberResultSchema);
    if (replay !== null) return replay;
    const [snap, profile] = await tx.getAll(teamRef, db.collection(COLLECTIONS.USERS).doc(newUid));
    if (!snap.exists) throw notTeamOwner();
    // deleteMyAccount deletes the profile before the sign-in, so a lookup that raced it must not add a ghost member.
    if (!profile.exists) throw userNotFound(input.teamId);
    const change = planAddMember(parseTeamDoc(input.teamId, snap.data()), callerUid, newUid, input.role);
    const added: AddMemberResult = {uid: newUid, role: input.role};
    tx.update(teamRef, {memberIds: change.memberIds, roles: change.roles});
    tx.set(newAuditRef(db, input.teamId), auditDoc({action: AUDIT_ACTIONS.MEMBER_ADDED, actorId: callerUid, targetId: newUid}));
    if (keyRef !== null) writeIdempotentResult(tx, keyRef, callerUid, fingerprint, added);
    return added;
  });

  logger.info("member_added", {teamId: input.teamId, uid: result.uid});
  return result;
});

export const removeMember = onCall(CALLABLE_OPTS, async (request): Promise<RemoveMemberResult> => {
  const callerUid = requireAuth(request);
  const {opId, ...input} = validateData(removeMemberSchema, request.data);
  const db = getDb();
  const teamRef = db.collection(COLLECTIONS.TEAMS).doc(input.teamId);
  const keyRef = opId === undefined ? null : idempotencyKeyRef(db, "removeMember", callerUid, opId);
  const fingerprint = requestFingerprint(input);

  const result = await db.runTransaction(async (tx) => {
    const replay = keyRef === null ? null : await readIdempotentResult(tx, keyRef, callerUid, fingerprint, removeMemberResultSchema);
    if (replay !== null) return replay;
    const snap = await tx.get(teamRef);
    if (!snap.exists) throw removeNotAllowed();
    const change = planRemoveMember(parseTeamDoc(input.teamId, snap.data()), callerUid, input.uid);
    const removed: RemoveMemberResult = {removed: input.uid};
    tx.update(teamRef, {memberIds: change.memberIds, roles: change.roles});
    tx.set(newAuditRef(db, input.teamId), auditDoc({action: AUDIT_ACTIONS.MEMBER_REMOVED, actorId: callerUid, targetId: input.uid}));
    if (keyRef !== null) writeIdempotentResult(tx, keyRef, callerUid, fingerprint, removed);
    return removed;
  });

  logger.info("member_removed", {teamId: input.teamId, uid: result.removed});
  return result;
});
