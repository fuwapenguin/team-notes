import {describe, expect, it} from "vitest";
import {ERROR_CODES} from "../../constants/tn_error_codes";
import {validateData} from "../../helpers/zod_helper";
import {addMemberSchema, removeMemberSchema} from "../../schemas/team_schemas";
import {expectHttpsError} from "../helpers/https_error.mock";

describe("addMemberSchema", () => {
  it("accepts a valid payload and normalises the email", () => {
    expect(validateData(addMemberSchema, {teamId: "t1", email: "  Ann@Example.COM ", role: "editor"})).toEqual({
      teamId: "t1",
      email: "ann@example.com",
      role: "editor",
    });
  });

  it("accepts an operation id", () => {
    expect(validateData(addMemberSchema, {teamId: "t1", email: "a@example.com", role: "viewer", opId: "op-12345678"}).opId).toBe("op-12345678");
  });

  it.each([
    ["missing fields", {}],
    ["bad email", {teamId: "t1", email: "nope", role: "editor"}],
    ["owner role", {teamId: "t1", email: "a@example.com", role: "owner"}],
    ["path in teamId", {teamId: "a/b", email: "a@example.com", role: "viewer"}],
    ["extra field", {teamId: "t1", email: "a@example.com", role: "viewer", admin: true}],
    ["not an object", "teams/t1"],
    ["short operation id", {teamId: "t1", email: "a@example.com", role: "viewer", opId: "x"}],
    ["operation id with a slash", {teamId: "t1", email: "a@example.com", role: "viewer", opId: "op/12345678"}],
  ])("rejects %s", (_label, data) => {
    expectHttpsError(() => validateData(addMemberSchema, data), "invalid-argument", ERROR_CODES.TN_VALIDATION_ERROR);
  });
});

describe("removeMemberSchema", () => {
  it("accepts teamId and uid", () => {
    expect(validateData(removeMemberSchema, {teamId: "t1", uid: "u1"})).toEqual({teamId: "t1", uid: "u1"});
  });

  it("rejects an empty uid, a dot teamId and a missing teamId", () => {
    expectHttpsError(() => validateData(removeMemberSchema, {teamId: "t1", uid: ""}), "invalid-argument", ERROR_CODES.TN_VALIDATION_ERROR);
    expectHttpsError(() => validateData(removeMemberSchema, {teamId: "..", uid: "u1"}), "invalid-argument", ERROR_CODES.TN_VALIDATION_ERROR);
    expectHttpsError(() => validateData(removeMemberSchema, {uid: "u1"}), "invalid-argument", ERROR_CODES.TN_VALIDATION_ERROR);
  });
});
