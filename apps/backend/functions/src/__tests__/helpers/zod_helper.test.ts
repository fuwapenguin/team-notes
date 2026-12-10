import {HttpsError} from "firebase-functions/v2/https";
import {describe, expect, it} from "vitest";
import {z} from "zod";
import {ERROR_CODES} from "../../constants/tn_error_codes";
import {validateData} from "../../helpers/zod_helper";
import {expectHttpsError} from "./https_error.mock";

describe("validateData", () => {
  const schema = z.strictObject({email: z.email(), age: z.number().int()});

  it("returns the parsed value", () => {
    expect(validateData(schema, {email: "a@example.com", age: 3})).toEqual({email: "a@example.com", age: 3});
  });

  it("reports issue paths and codes, never the rejected values", () => {
    const error: HttpsError = expectHttpsError(
      () => validateData(schema, {email: "private@person", age: "41"}),
      "invalid-argument",
      ERROR_CODES.TN_VALIDATION_ERROR,
    );
    const details = error.details as {issues: Array<{code: string; path: unknown[]}>};
    expect(details.issues.map((issue) => issue.path)).toEqual([["email"], ["age"]]);
    expect(JSON.stringify(details)).not.toContain("private@person");
    expect(JSON.stringify(details)).not.toContain("41");
  });
});
