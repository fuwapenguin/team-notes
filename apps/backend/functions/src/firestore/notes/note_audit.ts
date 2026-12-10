import {AUDIT_ACTIONS, SYSTEM_ACTOR, UNKNOWN_ACTOR} from "../../constants/audit_catalog";
import {AuditEntry} from "../logs/audit_emit";

const USER_AUTH_TYPES = new Set(["api_key", "app_user", "user"]);
const ADMIN_AUTH_TYPES = new Set(["service_account", "system"]);

const MAX_UID_LENGTH = 128;

const isUidShaped = (authId: string | undefined): authId is string =>
  authId !== undefined && authId.length > 0 && authId.length <= MAX_UID_LENGTH && !authId.includes("/");

const updatedByOf = (after: unknown): unknown => (after !== null && typeof after === "object" ? (after as {updatedBy?: unknown}).updatedBy : undefined);

// A create or update is attributed only when authId equals the updatedBy the rules pinned to the writer; a delete has no such field.
export function actorFromAuthContext(authType: string | undefined, authId: string | undefined, after: unknown): string {
  if (authType !== undefined && ADMIN_AUTH_TYPES.has(authType)) return SYSTEM_ACTOR;
  if (authType === undefined || !USER_AUTH_TYPES.has(authType) || !isUidShaped(authId)) return UNKNOWN_ACTOR;
  if (after === undefined) return authId;
  return updatedByOf(after) === authId ? authId : UNKNOWN_ACTOR;
}

/** The audit entry for one note write: ids and the action only, never the note's content; null when nothing existed on either side. */
export function noteAuditFor(noteId: string, actorId: string, before: unknown, after: unknown): AuditEntry | null {
  if (before === undefined && after !== undefined) return {action: AUDIT_ACTIONS.NOTE_CREATED, actorId, targetId: noteId};
  if (before !== undefined && after !== undefined) return {action: AUDIT_ACTIONS.NOTE_UPDATED, actorId, targetId: noteId};
  if (before !== undefined) return {action: AUDIT_ACTIONS.NOTE_DELETED, actorId, targetId: noteId};
  return null;
}
