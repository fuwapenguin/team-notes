import {QueryDocumentSnapshot} from "firebase-admin/firestore";
import {logger} from "firebase-functions/v2";
import {HttpsError, onCall} from "firebase-functions/v2/https";
import {DELETED_USER} from "../constants/audit_catalog";
import {CALLABLE_OPTS} from "../constants/callable_options";
import {COLLECTIONS} from "../constants/firestore_collections";
import {ERROR_CODES} from "../constants/tn_error_codes";
import {getDb} from "../firestore/db";
import {parseTeamDoc} from "../firestore/team/team_doc";
import {requireAuth} from "../helpers/auth_helper";
import {validateData} from "../helpers/zod_helper";
import {emptyRequestSchema} from "../schemas/user_schemas";
import {anonymiseAuditEntries, anonymiseNotes, deleteSignIn, leaveAndDeleteTeams} from "./account_erasure";
import {Json, toJson} from "./account_export";

const teamIdOf = (doc: QueryDocumentSnapshot): string | null => doc.ref.parent.parent?.id ?? null;

interface ExportResult {
  exportedAt: string;
  uid: string;
  profile: Json;
  teams: Array<{teamId: string; name: string; role: string | null}>;
  notes: Array<{teamId: string | null; noteId: string; title: Json; body: Json; createdAt: Json; updatedAt: Json}>;
  auditEntries: Array<{teamId: string | null; entryId: string; action: Json; targetId: Json; at: Json}>;
}

interface DeleteResult {
  deletedTeams: number;
  leftTeams: number;
  anonymisedNotes: number;
}

// GDPR Art. 15/20: the caller's profile, their teams (name, role), and from those teams the notes and audit entries that name them.
export const exportMyData = onCall(CALLABLE_OPTS, async (request): Promise<ExportResult> => {
  const uid = requireAuth(request);
  validateData(emptyRequestSchema, request.data);
  const db = getDb();
  const notes = db.collectionGroup(COLLECTIONS.TEAM_NOTES_SUBCOLLECTION);

  const [profileSnap, teamsSnap, authoredSnap, editedSnap, auditSnap] = await Promise.all([
    db.collection(COLLECTIONS.USERS).doc(uid).get(),
    db.collection(COLLECTIONS.TEAMS).where("memberIds", "array-contains", uid).get(),
    notes.where("authorId", "==", uid).get(),
    notes.where("updatedBy", "==", uid).get(),
    db.collectionGroup(COLLECTIONS.TEAM_AUDIT_LOG_SUBCOLLECTION).where("actorId", "==", uid).get(),
  ]);

  const teams = teamsSnap.docs.map((doc) => {
    const team = parseTeamDoc(doc.id, doc.data());
    return {teamId: doc.id, name: team.name, role: team.roles[uid] ?? null};
  });
  const memberOf = new Set(teams.map(({teamId}) => teamId));
  const inMemberTeam = (doc: QueryDocumentSnapshot): boolean => memberOf.has(teamIdOf(doc) ?? "");

  const noteDocs = new Map<string, QueryDocumentSnapshot>();
  for (const doc of [...authoredSnap.docs, ...editedSnap.docs]) {
    if (inMemberTeam(doc)) noteDocs.set(doc.ref.path, doc);
  }
  const exportedNotes = [...noteDocs.values()].map((doc) => {
    const data = doc.data();
    return {
      teamId: teamIdOf(doc),
      noteId: doc.id,
      title: toJson(data.title),
      body: toJson(data.body),
      createdAt: toJson(data.createdAt),
      updatedAt: toJson(data.updatedAt),
    };
  });

  const auditEntries = auditSnap.docs.filter(inMemberTeam).map((doc) => {
    const data = doc.data();
    return {teamId: teamIdOf(doc), entryId: doc.id, action: toJson(data.action), targetId: toJson(data.targetId), at: toJson(data.at)};
  });

  logger.info("account_exported", {uid, teams: teams.length, notes: exportedNotes.length, auditEntries: auditEntries.length});
  return {
    exportedAt: new Date().toISOString(),
    uid,
    profile: profileSnap.exists ? toJson(profileSnap.data()) : null,
    teams,
    notes: exportedNotes,
    auditEntries,
  };
});

async function deletionStep<T>(uid: string, step: string, run: () => Promise<T>, passHttpsErrors = false): Promise<T> {
  try {
    return await run();
  } catch (error: unknown) {
    if (passHttpsErrors && error instanceof HttpsError) throw error;
    logger.error("account_deletion_step_failed", {uid, step, errorCode: String((error as {code?: unknown} | null)?.code ?? "unknown")});
    throw new HttpsError(ERROR_CODES.FIREBASE_INTERNAL, "Your account could not be fully deleted. Please try again.", {
      code: ERROR_CODES.TN_ACCOUNT_DELETION_INCOMPLETE,
    });
  }
}

// GDPR Art. 17. Every step tolerates a previous partial run, so the app can simply call it again.
export const deleteMyAccount = onCall(CALLABLE_OPTS, async (request): Promise<DeleteResult> => {
  const uid = requireAuth(request);
  validateData(emptyRequestSchema, request.data);
  const db = getDb();

  const plan = await deletionStep(uid, "leave_teams", () => leaveAndDeleteTeams(db, uid, uid), true);
  const deletedTeams = new Set(plan.deleteTeamIds);
  const anonymisedNotes = await deletionStep(uid, "anonymise_notes", () => anonymiseNotes(db, uid, deletedTeams));
  const anonymisedAuditEntries = await deletionStep(uid, "anonymise_audit_entries", () => anonymiseAuditEntries(db, uid, deletedTeams));
  await deletionStep(uid, "delete_profile", () => db.collection(COLLECTIONS.USERS).doc(uid).delete());
  await deleteSignIn(uid);
  // An addMember whose transaction read the profile before it was deleted can still commit after the first pass.
  const late = await deletionStep(uid, "leave_teams_again", () => leaveAndDeleteTeams(db, uid, DELETED_USER));
  if (late.leaveTeams.length > 0) {
    await deletionStep(uid, "anonymise_audit_entries_again", () => anonymiseAuditEntries(db, uid, new Set(late.deleteTeamIds)));
  }

  const deleted = plan.deleteTeamIds.length + late.deleteTeamIds.length;
  const left = plan.leaveTeams.length + late.leaveTeams.length;
  logger.info("account_deleted", {uid, deletedTeams: deleted, leftTeams: left, anonymisedNotes, anonymisedAuditEntries});
  return {deletedTeams: deleted, leftTeams: left, anonymisedNotes};
});
