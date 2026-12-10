import {logger} from "firebase-functions/v2";
import {onDocumentWrittenWithAuthContext} from "firebase-functions/v2/firestore";
import {UNKNOWN_ACTOR} from "../../constants/audit_catalog";
import {COLLECTIONS} from "../../constants/firestore_collections";
import {getDb} from "../db";
import {auditDoc} from "../logs/audit_emit";
import {actorFromAuthContext, noteAuditFor} from "./note_audit";

const GRPC_ALREADY_EXISTS = 6;

export const onNoteWritten = onDocumentWrittenWithAuthContext(
  {document: `${COLLECTIONS.TEAMS}/{teamId}/${COLLECTIONS.TEAM_NOTES_SUBCOLLECTION}/{noteId}`, retry: true},
  async (event) => {
    const {teamId, noteId} = event.params;
    const before = event.data?.before.exists ? event.data.before.data() : undefined;
    const after = event.data?.after.exists ? event.data.after.data() : undefined;
    const actorId = actorFromAuthContext(event.authType, event.authId, after);
    if (actorId === UNKNOWN_ACTOR) logger.warn("note_audit_actor_unknown", {teamId, noteId, authType: event.authType});
    const entry = noteAuditFor(noteId, actorId, before, after);
    if (entry === null) return;
    const db = getDb();
    const teamRef = db.collection(COLLECTIONS.TEAMS).doc(teamId);
    // The event id as doc id makes a redelivered event a no-op instead of a second entry.
    const entryRef = teamRef.collection(COLLECTIONS.TEAM_AUDIT_LOG_SUBCOLLECTION).doc(event.id);
    try {
      // One transaction, so the onTeamDeleted cascade cannot slip in between the check and the write and leave an orphan entry.
      await db.runTransaction(async (tx) => {
        const [team, existing] = await tx.getAll(teamRef, entryRef);
        if (team.exists && !existing.exists) tx.create(entryRef, auditDoc(entry));
      });
    } catch (error: unknown) {
      if ((error as {code?: unknown} | null)?.code === GRPC_ALREADY_EXISTS) return;
      logger.error("note_audit_write_failed", {teamId, noteId, eventId: event.id});
      throw error;
    }
  },
);
