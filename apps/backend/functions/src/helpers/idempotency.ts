import {createHash} from "node:crypto";
import {DocumentReference, DocumentSnapshot, FieldValue, Firestore, Timestamp, Transaction} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {z} from "zod";
import {COLLECTIONS} from "../constants/firestore_collections";
import {ERROR_CODES} from "../constants/tn_error_codes";

const KEY_LIFETIME_MS = 24 * 60 * 60 * 1000;

const sha256 = (value: string): string => createHash("sha256").update(value).digest("hex");

/** Deterministic doc id for a client key, scoped to one callable and one caller so keys never collide across either. */
export const idempotentDocId = (scope: string, opId: string): string => sha256(`${scope} ${opId}`);

/** The fingerprint of a request, so a key sent again with another payload is refused instead of replayed. */
export const requestFingerprint = (payload: Record<string, unknown>): string =>
  sha256(
    JSON.stringify(
      Object.keys(payload)
        .sort()
        .map((key) => [key, payload[key]]),
    ),
  );

export const idempotencyKeyRef = (db: Firestore, callable: string, uid: string, opId: string): DocumentReference =>
  db.collection(COLLECTIONS.IDEMPOTENCY_KEYS).doc(idempotentDocId(`${callable}:${uid}`, opId));

const storedKeySchema = z.object({uid: z.string(), fingerprint: z.string(), result: z.unknown()});

/** The stored result in a key snapshot; null when absent or expired, because TTL deletes expired keys only eventually. */
export function idempotentResultFrom<T>(snap: DocumentSnapshot, uid: string, fingerprint: string, resultSchema: z.ZodType<T>, now = Date.now()): T | null {
  if (!snap.exists) return null;
  const expiresAt: unknown = snap.get("expiresAt");
  if (expiresAt instanceof Timestamp && expiresAt.toMillis() <= now) return null;
  const stored = storedKeySchema.safeParse(snap.data());
  const result = stored.success ? resultSchema.safeParse(stored.data.result) : null;
  if (!stored.success || stored.data.uid !== uid || stored.data.fingerprint !== fingerprint || !result?.success) {
    throw new HttpsError(ERROR_CODES.FIREBASE_FAILED_PRECONDITION, "This operation id was already used for another request.", {
      code: ERROR_CODES.TN_IDEMPOTENCY_KEY_REUSED,
    });
  }
  return result.data;
}

/** Reads a stored result inside the caller's transaction, before any write; null on a first call or an expired key. */
export async function readIdempotentResult<T>(
  tx: Transaction,
  ref: DocumentReference,
  uid: string,
  fingerprint: string,
  resultSchema: z.ZodType<T>,
): Promise<T | null> {
  return idempotentResultFrom(await tx.get(ref), uid, fingerprint, resultSchema);
}

export function writeIdempotentResult(tx: Transaction, ref: DocumentReference, uid: string, fingerprint: string, result: Record<string, unknown>): void {
  tx.set(ref, {uid, fingerprint, result, createdAt: FieldValue.serverTimestamp(), expiresAt: Timestamp.fromMillis(Date.now() + KEY_LIFETIME_MS)});
}
