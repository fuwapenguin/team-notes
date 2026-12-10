import {Firestore, Timestamp} from "firebase-admin/firestore";
import {logger} from "firebase-functions/v2";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {COLLECTIONS} from "../../constants/firestore_collections";
import {getDb} from "../db";
import {AUDIT_RETENTION_DAYS, retentionCutoff} from "./retention_policies";

const PAGE_SIZE = 400;

export async function purgeExpiredAuditEntries(db: Firestore, now: Date, retentionDays = AUDIT_RETENTION_DAYS): Promise<number> {
  const cutoff = Timestamp.fromDate(retentionCutoff(now, retentionDays));
  let deleted = 0;
  for (;;) {
    const page = await db.collectionGroup(COLLECTIONS.TEAM_AUDIT_LOG_SUBCOLLECTION).where("at", "<", cutoff).limit(PAGE_SIZE).get();
    if (page.empty) return deleted;
    const batch = db.batch();
    page.docs.forEach((doc) => batch.delete(doc.ref));
    await batch.commit();
    deleted += page.size;
  }
}

export const purgeAuditLog = onSchedule({schedule: "every day 03:00", timeZone: "Europe/Amsterdam"}, async () => {
  const deleted = await purgeExpiredAuditEntries(getDb(), new Date());
  logger.info("audit_entries_purged", {deleted});
});
