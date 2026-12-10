import {DocumentSnapshot, Timestamp} from "firebase-admin/firestore";
import {describe, expect, it} from "vitest";
import {z} from "zod";
import {ERROR_CODES} from "../../constants/tn_error_codes";
import {idempotentDocId, idempotentResultFrom, requestFingerprint} from "../../helpers/idempotency";

describe("idempotentDocId", () => {
  it("is stable for the same scope and key", () => {
    expect(idempotentDocId("addMember:u1", "op-1")).toBe(idempotentDocId("addMember:u1", "op-1"));
  });

  it("differs per caller and per callable", () => {
    const id = idempotentDocId("addMember:u1", "op-1");
    expect(idempotentDocId("addMember:u2", "op-1")).not.toBe(id);
    expect(idempotentDocId("removeMember:u1", "op-1")).not.toBe(id);
  });

  it("is a single path segment", () => {
    expect(idempotentDocId("a/b", "c/d")).toMatch(/^[0-9a-f]{64}$/);
  });
});

describe("requestFingerprint", () => {
  it("ignores key order and changes with any value", () => {
    expect(requestFingerprint({teamId: "t", uid: "u"})).toBe(requestFingerprint({uid: "u", teamId: "t"}));
    expect(requestFingerprint({teamId: "t", uid: "u"})).not.toBe(requestFingerprint({teamId: "t", uid: "v"}));
  });
});

describe("idempotentResultFrom", () => {
  const NOW = 1_000_000;
  const resultSchema = z.strictObject({removed: z.string()});
  const snap = (data?: Record<string, unknown>): DocumentSnapshot =>
    ({exists: data !== undefined, data: () => data, get: (field: string) => data?.[field]}) as unknown as DocumentSnapshot;
  const stored = (expiresAt: number, overrides: Record<string, unknown> = {}) =>
    snap({uid: "u1", fingerprint: "fp", result: {removed: "u2"}, expiresAt: Timestamp.fromMillis(expiresAt), ...overrides});

  it("returns null when no key is stored", () => {
    expect(idempotentResultFrom(snap(), "u1", "fp", resultSchema, NOW)).toBeNull();
  });

  it("replays a live key", () => {
    expect(idempotentResultFrom(stored(NOW + 1), "u1", "fp", resultSchema, NOW)).toEqual({removed: "u2"});
  });

  it("treats a key past expiresAt as absent, even with another payload", () => {
    expect(idempotentResultFrom(stored(NOW), "u1", "fp", resultSchema, NOW)).toBeNull();
    expect(idempotentResultFrom(stored(NOW - 1, {fingerprint: "other"}), "u1", "fp", resultSchema, NOW)).toBeNull();
  });

  it("refuses a live key reused with another payload, by another caller or with a malformed result", () => {
    for (const overrides of [{fingerprint: "other"}, {uid: "u9"}, {result: {removed: 1}}]) {
      try {
        idempotentResultFrom(stored(NOW + 1, overrides), "u1", "fp", resultSchema, NOW);
        expect.fail("expected a refusal");
      } catch (error: unknown) {
        expect(error).toMatchObject({code: "failed-precondition", details: {code: ERROR_CODES.TN_IDEMPOTENCY_KEY_REUSED}});
      }
    }
  });
});
