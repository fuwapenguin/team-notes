import {describe, expect, it} from "vitest";
import {ERROR_CODES} from "../../constants/tn_error_codes";
import {validateData} from "../../helpers/zod_helper";
import {emptyRequestSchema} from "../../schemas/user_schemas";
import {expectHttpsError} from "../helpers/https_error.mock";

describe("emptyRequestSchema", () => {
  it("accepts {}, null and undefined but nothing else", () => {
    expect(() => validateData(emptyRequestSchema, {})).not.toThrow();
    expect(() => validateData(emptyRequestSchema, null)).not.toThrow();
    expect(() => validateData(emptyRequestSchema, undefined)).not.toThrow();
    expectHttpsError(() => validateData(emptyRequestSchema, {uid: "someone-else"}), "invalid-argument", ERROR_CODES.TN_VALIDATION_ERROR);
  });
});
