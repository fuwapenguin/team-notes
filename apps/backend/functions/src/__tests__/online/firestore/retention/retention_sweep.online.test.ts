import {Timestamp} from "firebase-admin/firestore";
import {beforeEach, describe, expect, it} from "vitest";
import {AUDIT_ACTIONS, SYSTEM_ACTOR} from "../../../../constants/audit_catalog";
import {purgeExpiredAuditEntries} from "../../../../firestore/retention/retention_sweep";
import {auditLogPath, clearFirestore, db, uniqueId} from "../../helpers/emulator.helper";

const DAY = 24 * 60 * 60 * 1000;

describe("purgeExpiredAuditEntries (online)", () => {
  beforeEach(async () => {
    await clearFirestore();
  });

  it("deletes entries older than 365 days across all teams and keeps newer ones", async () => {
    const now = new Date();
    const teamA = uniqueId("purge-a");
    const teamB = uniqueId("purge-b");
    const entry = (ageMs: number) => ({
      action: AUDIT_ACTIONS.NOTE_CREATED,
      actorId: SYSTEM_ACTOR,
      targetId: "n",
      at: Timestamp.fromMillis(now.getTime() - ageMs),
    });
    await Promise.all([
      db.doc(`${auditLogPath(teamA)}/old`).set(entry(400 * DAY)),
      db.doc(`${auditLogPath(teamA)}/fresh`).set(entry(10 * DAY)),
      db.doc(`${auditLogPath(teamB)}/just-expired`).set(entry(365 * DAY + 1000)),
      db.doc(`${auditLogPath(teamB)}/almost`).set(entry(364 * DAY)),
    ]);

    const deleted = await purgeExpiredAuditEntries(db, now);

    expect(deleted).toBe(2);
    const ids = async (teamId: string) => (await db.collection(auditLogPath(teamId)).get()).docs.map((d) => d.id).sort();
    expect(await ids(teamA)).toEqual(["fresh"]);
    expect(await ids(teamB)).toEqual(["almost"]);
  });
});
