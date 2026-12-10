import {describe, expect, it} from "vitest";
import {ERROR_CODES} from "../../constants/tn_error_codes";

describe("ERROR_CODES", () => {
  it("gives every project code the TN_ prefix and its own name as value", () => {
    const projectCodes = Object.entries(ERROR_CODES).filter(([key]) => !key.startsWith("FIREBASE_"));
    expect(projectCodes.length).toBeGreaterThan(0);
    for (const [key, value] of projectCodes) {
      expect(key).toMatch(/^TN_[A-Z_]+$/);
      expect(value).toBe(key);
    }
  });
});
