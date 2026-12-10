import {getAuth} from "firebase-admin/auth";
import {DocumentReference, Firestore, QueryDocumentSnapshot} from "firebase-admin/firestore";
import {logger} from "firebase-functions/v2";
import {HttpsError} from "firebase-functions/v2/https";
import {AUDIT_ACTIONS, DELETED_USER, SYSTEM_ACTOR} from "../constants/audit_catalog";
import {COLLECTIONS} from "../constants/firestore_collections";
import {ERROR_CODES} from "../constants/tn_error_codes";
import {auditDoc, newAuditRef} from "../firestore/logs/audit_emit";
import {withoutMember} from "../firestore/team/membership_plan";
import {parseTeamDoc} from "../firestore/team/team_doc";
import {authErrorCode} from "../helpers/auth_helper";
import {noteRefsSchema} from "../schemas/note_schemas";
import {TeamDoc, TeamRole} from "../schemas/team_schemas";

const GRPC_NOT_FOUND = 5;
const NOTE_TRANSACTIONS_IN_PARALLEL = 20;
const MEMBER_ACTIONS: ReadonlySet<string> = new Set([AUDIT_ACTIONS.MEMBER_ADDED, AUDIT_ACTIONS.MEMBER_REMOVED]);

export interface TeamWithId {
  id: string;
  team: TeamDoc;
}

export interface AccountDeletionPlan {
  deleteTeamIds: string[];
  leaveTeams: Array<{id: string; memberIds: string[]; roles: Record<string, TeamRole>}>;
}

/** Decides what happens to each team of a user deleting their account: solely owned teams are deleted, the others left. */
export function planAccountDeletion(uid: string, teams: TeamWithId[]): AccountDeletionPlan {
  const blocking = teams.filter(({team}) => team.ownerId === uid && team.memberIds.some((member) => member !== uid));
  if (blocking.length > 0) {
    throw new HttpsError(ERROR_CODES.FIREBASE_FAILED_PRECONDITION, "You own a team that still has other members. Remove them or transfer the team first.", {
      code: ERROR_CODES.TN_OWNS_TEAM_WITH_MEMBERS,
      teamIds: blocking.map(({id}) => id),
    });
  }
  const plan: AccountDeletionPlan = {deleteTeamIds: [], leaveTeams: []};
  for (const {id, team} of teams) {
    if (team.ownerId === uid) plan.deleteTeamIds.push(id);
    else if (team.memberIds.includes(uid)) plan.leaveTeams.push({id, ...withoutMember(team, uid)});
  }
  return plan;
}

/** Deletes the user's solo teams and removes them from every other team, writing `member.removed` with the given target. */
export async function leaveAndDeleteTeams(db: Firestore, uid: string, removedTargetId: string): Promise<AccountDeletionPlan> {
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(db.collection(COLLECTIONS.TEAMS).where("memberIds", "array-contains", uid));
    const plan = planAccountDeletion(
      uid,
      snap.docs.map((doc) => ({id: doc.id, team: parseTeamDoc(doc.id, doc.data())})),
    );
    for (const teamId of plan.deleteTeamIds) {
      tx.delete(db.collection(COLLECTIONS.TEAMS).doc(teamId));
    }
    for (const team of plan.leaveTeams) {
      tx.update(db.collection(COLLECTIONS.TEAMS).doc(team.id), {memberIds: team.memberIds, roles: team.roles});
      tx.set(newAuditRef(db, team.id), auditDoc({action: AUDIT_ACTIONS.MEMBER_REMOVED, actorId: SYSTEM_ACTOR, targetId: removedTargetId}));
    }
    return plan;
  });
}

/** The author fields of a stored note that point at the user, replaced; a malformed note is logged and still compared field by field. */
export function anonymisedNoteFields(uid: string, path: string, data: unknown): Record<string, string> {
  if (!noteRefsSchema.safeParse(data).success) logger.warn("note_refs_malformed", {path});
  const raw = (data ?? {}) as Record<string, unknown>;
  const fields: Record<string, string> = {};
  if (raw.authorId === uid) fields.authorId = DELETED_USER;
  if (raw.updatedBy === uid) fields.updatedBy = DELETED_USER;
  return fields;
}

const teamIdOf = (doc: QueryDocumentSnapshot): string | undefined => doc.ref.parent.parent?.id;

function outsideTeams(docs: QueryDocumentSnapshot[], skipTeamIds: Set<string>): QueryDocumentSnapshot[] {
  const unique = new Map<string, QueryDocumentSnapshot>();
  for (const doc of docs) {
    const teamId = teamIdOf(doc);
    if (teamId !== undefined && !skipTeamIds.has(teamId)) unique.set(doc.ref.path, doc);
  }
  return [...unique.values()];
}

// Re-read in its own transaction, so an edit made after the query is never overwritten and a note deleted meanwhile is skipped.
async function anonymiseNote(db: Firestore, uid: string, ref: DocumentReference): Promise<boolean> {
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return false;
    const fields = anonymisedNoteFields(uid, ref.path, snap.data());
    if (Object.keys(fields).length === 0) return false;
    tx.update(ref, fields);
    return true;
  });
}

/** Replaces the user's uid on every note they wrote or last edited, outside the teams being deleted; returns the notes changed. */
export async function anonymiseNotes(db: Firestore, uid: string, skipTeamIds: Set<string>): Promise<number> {
  const notes = db.collectionGroup(COLLECTIONS.TEAM_NOTES_SUBCOLLECTION);
  const [byAuthor, byEditor] = await Promise.all([notes.where("authorId", "==", uid).get(), notes.where("updatedBy", "==", uid).get()]);
  const docs = outsideTeams([...byAuthor.docs, ...byEditor.docs], skipTeamIds);
  let updated = 0;
  for (let start = 0; start < docs.length; start += NOTE_TRANSACTIONS_IN_PARALLEL) {
    const results = await Promise.all(docs.slice(start, start + NOTE_TRANSACTIONS_IN_PARALLEL).map((doc) => anonymiseNote(db, uid, doc.ref)));
    updated += results.filter(Boolean).length;
  }
  return updated;
}

/** Replaces the user's uid as actor, and as target of member entries, in every audit log outside the teams being deleted. */
export async function anonymiseAuditEntries(db: Firestore, uid: string, skipTeamIds: Set<string>): Promise<number> {
  const entries = db.collectionGroup(COLLECTIONS.TEAM_AUDIT_LOG_SUBCOLLECTION);
  const [asActor, asTarget] = await Promise.all([entries.where("actorId", "==", uid).get(), entries.where("targetId", "==", uid).get()]);
  const changes = new Map<string, {ref: DocumentReference; fields: Record<string, string>}>();
  for (const doc of outsideTeams(asActor.docs, skipTeamIds)) {
    changes.set(doc.ref.path, {ref: doc.ref, fields: {actorId: DELETED_USER}});
  }
  for (const doc of outsideTeams(asTarget.docs, skipTeamIds)) {
    if (!MEMBER_ACTIONS.has(String(doc.get("action")))) continue;
    const change = changes.get(doc.ref.path) ?? {ref: doc.ref, fields: {}};
    change.fields.targetId = DELETED_USER;
    changes.set(doc.ref.path, change);
  }
  const writer = db.bulkWriter();
  const writes = [...changes.values()].map(({ref, fields}) =>
    writer.update(ref, fields).then(
      () => true,
      (error: unknown) => {
        // Purged by the retention sweep meanwhile: nothing left to anonymise.
        if ((error as {code?: unknown} | null)?.code === GRPC_NOT_FOUND) return false;
        throw error;
      },
    ),
  );
  const settled = Promise.allSettled(writes);
  await writer.close();
  const results = await settled;
  const failed = results.find((result): result is PromiseRejectedResult => result.status === "rejected");
  if (failed !== undefined) throw failed.reason;
  return results.filter((result) => result.status === "fulfilled" && result.value).length;
}

/** Deletes the sign-in; one already gone counts as deleted, so a retried deletion completes. */
export async function deleteSignIn(uid: string): Promise<void> {
  try {
    await getAuth().deleteUser(uid);
  } catch (error: unknown) {
    const errorCode = authErrorCode(error);
    if (errorCode === "auth/user-not-found") return;
    logger.error("account_sign_in_delete_failed", {uid, errorCode});
    throw new HttpsError(ERROR_CODES.FIREBASE_INTERNAL, "Your account could not be fully deleted. Please try again.", {
      code: ERROR_CODES.TN_ACCOUNT_DELETION_INCOMPLETE,
    });
  }
}
