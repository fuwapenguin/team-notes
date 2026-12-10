import {describe, expect, it} from "vitest";
import {ERROR_CODES} from "../../constants/tn_error_codes";
import {authErrorCode, requireAuth} from "../../helpers/auth_helper";
import {expectHttpsError} from "./https_error.mock";

describe("requireAuth", () => {
  it("returns the uid of a signed-in caller", () => {
    expect(requireAuth({auth: {uid: "u1", token: {} as never, rawToken: ""}})).toBe("u1");
  });

  it("rejects an anonymous request", () => {
    expectHttpsError(() => requireAuth({}), "unauthenticated", ERROR_CODES.TN_UNAUTHENTICATED);
  });
});

describe("authErrorCode", () => {
  it("returns the code of an Auth error and unknown for anything else", () => {
    expect(authErrorCode({code: "auth/user-not-found", message: "x"})).toBe("auth/user-not-found");
    expect(authErrorCode(new Error("plain"))).toBe("unknown");
    expect(authErrorCode(null)).toBe("unknown");
  });
});
