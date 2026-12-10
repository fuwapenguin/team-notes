import {logger} from "firebase-functions/v2";
import {describe, expect, it, vi} from "vitest";
import {ERROR_CODES} from "../../../constants/tn_error_codes";
import {parseTeamDoc} from "../../../firestore/team/team_doc";
import {teamFixture} from "../../fixtures/teams";
import {expectHttpsError} from "../../helpers/https_error.mock";

describe("parseTeamDoc", () => {
  it("returns a well-formed team", () => {
    expect(parseTeamDoc("t1", teamFixture())).toEqual(teamFixture());
  });

  it("fails with TN_TEAM_DATA_INVALID on a malformed team and logs the id and issue count only", () => {
    expectHttpsError(() => parseTeamDoc("t1", {name: "Secret team", ownerId: 7}), "internal", ERROR_CODES.TN_TEAM_DATA_INVALID);
    expect(logger.error).toHaveBeenCalledWith("team_doc_malformed", {teamId: "t1", issueCount: expect.any(Number)});
    expect(JSON.stringify(vi.mocked(logger.error).mock.calls)).not.toContain("Secret team");
  });
});
