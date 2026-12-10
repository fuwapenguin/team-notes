import {getFirestore} from "firebase-admin/firestore";
import {logger} from "firebase-functions/v2";
import {HttpsError} from "firebase-functions/v2/https";
import {beforeEach, describe, expect, it, vi} from "vitest";
import {deleteMyAccount} from "../../auth/user_auth";
import {ERROR_CODES} from "../../constants/tn_error_codes";

type Handler = (request: {data: unknown; auth?: {uid: string}}) => Promise<unknown>;
const call = (): Promise<unknown> => (deleteMyAccount as unknown as Handler)({data: {}, auth: {uid: "u1"}});
const db = vi.mocked(getFirestore());

describe("deleteMyAccount step failures", () => {
  beforeEach(() => {
    vi.mocked(logger.error).mockClear();
    db.runTransaction.mockReset();
    db.collectionGroup.mockReset();
  });

  it("maps an unexpected failure of the first step to TN_ACCOUNT_DELETION_INCOMPLETE and logs the step", async () => {
    db.runTransaction.mockRejectedValue(Object.assign(new Error("unavailable"), {code: 14}));

    await expect(call()).rejects.toMatchObject({code: "internal", details: {code: ERROR_CODES.TN_ACCOUNT_DELETION_INCOMPLETE}});
    expect(logger.error).toHaveBeenCalledWith("account_deletion_step_failed", {uid: "u1", step: "leave_teams", errorCode: "14"});
  });

  it("passes a refusal of the first step through unchanged", async () => {
    const refusal = new HttpsError("failed-precondition", "owns a team", {code: ERROR_CODES.TN_OWNS_TEAM_WITH_MEMBERS});
    db.runTransaction.mockRejectedValue(refusal);

    await expect(call()).rejects.toBe(refusal);
  });

  it("maps a failure after the teams were left to TN_ACCOUNT_DELETION_INCOMPLETE", async () => {
    db.runTransaction.mockResolvedValue({deleteTeamIds: [], leaveTeams: []});
    db.collectionGroup.mockImplementation(() => {
      throw new Error("query failed");
    });

    await expect(call()).rejects.toMatchObject({code: "internal", details: {code: ERROR_CODES.TN_ACCOUNT_DELETION_INCOMPLETE}});
    expect(logger.error).toHaveBeenCalledWith("account_deletion_step_failed", {uid: "u1", step: "anonymise_notes", errorCode: "unknown"});
  });
});
