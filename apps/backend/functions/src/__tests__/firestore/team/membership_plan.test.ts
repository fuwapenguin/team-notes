import {describe, expect, it} from "vitest";
import {ERROR_CODES} from "../../../constants/tn_error_codes";
import {planAddMember, planRemoveMember} from "../../../firestore/team/membership_plan";
import {teamFixture} from "../../fixtures/teams";
import {expectHttpsError} from "../../helpers/https_error.mock";

describe("planAddMember", () => {
  it("adds the user to memberIds and roles", () => {
    const change = planAddMember(teamFixture(), "owner", "newbie", "viewer");
    expect(change.memberIds).toEqual(["owner", "editor", "viewer", "newbie"]);
    expect(change.roles).toEqual({owner: "owner", editor: "editor", viewer: "viewer", newbie: "viewer"});
  });

  it("rejects a caller who is not the owner", () => {
    expectHttpsError(() => planAddMember(teamFixture(), "editor", "newbie", "viewer"), "permission-denied", ERROR_CODES.TN_NOT_TEAM_OWNER);
  });

  it("rejects an existing member", () => {
    expectHttpsError(() => planAddMember(teamFixture(), "owner", "editor", "viewer"), "failed-precondition", ERROR_CODES.TN_ALREADY_MEMBER);
  });

  it("does not mutate the input team", () => {
    const original = teamFixture();
    planAddMember(original, "owner", "newbie", "editor");
    expect(original).toEqual(teamFixture());
  });
});

describe("planRemoveMember", () => {
  it("lets the owner remove a member", () => {
    const change = planRemoveMember(teamFixture(), "owner", "editor");
    expect(change.memberIds).toEqual(["owner", "viewer"]);
    expect(change.roles).toEqual({owner: "owner", viewer: "viewer"});
  });

  it("lets a member remove themself", () => {
    const change = planRemoveMember(teamFixture(), "viewer", "viewer");
    expect(change.memberIds).toEqual(["owner", "editor"]);
  });

  it("never removes the owner", () => {
    expectHttpsError(() => planRemoveMember(teamFixture(), "owner", "owner"), "failed-precondition", ERROR_CODES.TN_CANNOT_REMOVE_OWNER);
  });

  it("denies a member removing someone else", () => {
    expectHttpsError(() => planRemoveMember(teamFixture(), "editor", "viewer"), "permission-denied", ERROR_CODES.TN_REMOVE_NOT_ALLOWED);
  });

  it("denies an outsider, even removing themself", () => {
    expectHttpsError(() => planRemoveMember(teamFixture(), "stranger", "stranger"), "permission-denied", ERROR_CODES.TN_REMOVE_NOT_ALLOWED);
  });

  it("reports not-found for a non-member target", () => {
    expectHttpsError(() => planRemoveMember(teamFixture(), "owner", "stranger"), "not-found", ERROR_CODES.TN_MEMBER_NOT_FOUND);
  });
});
