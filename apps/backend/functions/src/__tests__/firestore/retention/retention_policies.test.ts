import {describe, expect, it} from "vitest";
import {AUDIT_RETENTION_DAYS, isExpired, retentionCutoff} from "../../../firestore/retention/retention_policies";

const now = new Date("2026-06-15T03:00:00.000Z");

describe("retentionCutoff", () => {
  it("is exactly 365 days before the injected clock", () => {
    expect(AUDIT_RETENTION_DAYS).toBe(365);
    expect(retentionCutoff(now, AUDIT_RETENTION_DAYS).toISOString()).toBe("2025-06-15T03:00:00.000Z");
  });

  it("rejects a non-positive or fractional retention", () => {
    expect(() => retentionCutoff(now, 0)).toThrow(RangeError);
    expect(() => retentionCutoff(now, 1.5)).toThrow(RangeError);
  });
});

describe("isExpired", () => {
  it("expires entries older than the cutoff only", () => {
    expect(isExpired(new Date("2025-06-15T02:59:59.999Z"), now, 365)).toBe(true);
    expect(isExpired(new Date("2025-06-15T03:00:00.000Z"), now, 365)).toBe(false);
    expect(isExpired(new Date("2026-01-01T00:00:00.000Z"), now, 365)).toBe(false);
  });
});
