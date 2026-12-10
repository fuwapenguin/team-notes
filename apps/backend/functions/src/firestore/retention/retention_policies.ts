export const AUDIT_RETENTION_DAYS = 365;

const DAY_MS = 24 * 60 * 60 * 1000;

export function retentionCutoff(now: Date, retentionDays: number): Date {
  if (!Number.isInteger(retentionDays) || retentionDays < 1) throw new RangeError("retentionDays must be a positive integer.");
  return new Date(now.getTime() - retentionDays * DAY_MS);
}

export function isExpired(at: Date, now: Date, retentionDays: number): boolean {
  return at.getTime() < retentionCutoff(now, retentionDays).getTime();
}
