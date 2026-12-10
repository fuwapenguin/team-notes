export const COLLECTIONS = {
  USERS: "users",
  TEAMS: "teams",
  TEAM_NOTES_SUBCOLLECTION: "notes",
  TEAM_AUDIT_LOG_SUBCOLLECTION: "auditLog",
  // Backend only: the stored result of a retried callable, ended by TTL on `expiresAt`.
  IDEMPOTENCY_KEYS: "idempotencyKeys",
} as const;
