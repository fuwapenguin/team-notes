import {Timestamp} from "firebase-admin/firestore";
import {describe, expect, it} from "vitest";
import {toJson} from "../../auth/account_export";

describe("toJson", () => {
  it("turns timestamps into ISO strings recursively", () => {
    const at = Timestamp.fromDate(new Date("2026-01-02T03:04:05.000Z"));
    expect(toJson({createdAt: at, list: [at], n: 1, skip: undefined})).toEqual({
      createdAt: "2026-01-02T03:04:05.000Z",
      list: ["2026-01-02T03:04:05.000Z"],
      n: 1,
      skip: null,
    });
  });
});
