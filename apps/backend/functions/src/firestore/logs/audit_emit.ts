import {DocumentReference, FieldValue, Firestore} from "firebase-admin/firestore";
import {AuditAction} from "../../constants/audit_catalog";
import {COLLECTIONS} from "../../constants/firestore_collections";

export interface AuditEntry {
  action: AuditAction;
  actorId: string;
  targetId: string;
}

// The audit fields alone: whatever else the caller holds (a note title, a body) never reaches the log.
export function auditFields(entry: AuditEntry): AuditEntry {
  return {action: entry.action, actorId: entry.actorId, targetId: entry.targetId};
}

export function auditDoc(entry: AuditEntry): AuditEntry & {at: FieldValue} {
  return {...auditFields(entry), at: FieldValue.serverTimestamp()};
}

export function newAuditRef(db: Firestore, teamId: string): DocumentReference {
  return db.collection(COLLECTIONS.TEAMS).doc(teamId).collection(COLLECTIONS.TEAM_AUDIT_LOG_SUBCOLLECTION).doc();
}
