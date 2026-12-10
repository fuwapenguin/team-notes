import {logger} from "firebase-functions/v2";
import {beforeEach, describe, expect, it, vi} from "vitest";
import {anonymisedNoteFields, planAccountDeletion} from "../../auth/account_erasure";
import {DELETED_USER} from "../../constants/audit_catalog";
import {ERROR_CODES} from "../../constants/tn_error_codes";
import {teamFixture} from "../fixtures/teams";
import {expectHttpsError} from "../helpers/https_error.mock";

describe("planAccountDeletion", () => {
  it("fails while the user owns a team with other members, naming the team", () => {
    const error = expectHttpsError(
      () => planAccountDeletion("owner", [{id: "t1", team: teamFixture()}]),
      "failed-precondition",
      ERROR_CODES.TN_OWNS_TEAM_WITH_MEMBERS,
    );
    expect(error.details).toMatchObject({teamIds: ["t1"]});
  });

  it("deletes solely owned teams and leaves the others", () => {
    const solo = teamFixture({ownerId: "me", memberIds: ["me"], roles: {me: "owner"}});
    const other = teamFixture({memberIds: ["owner", "me"], roles: {owner: "owner", me: "editor"}});
    const plan = planAccountDeletion("me", [
      {id: "solo", team: solo},
      {id: "other", team: other},
    ]);
    expect(plan.deleteTeamIds).toEqual(["solo"]);
    expect(plan.leaveTeams).toEqual([{id: "other", memberIds: ["owner"], roles: {owner: "owner"}}]);
  });

  it("returns an empty plan for a user without teams", () => {
    expect(planAccountDeletion("me", [])).toEqual({deleteTeamIds: [], leaveTeams: []});
  });
});

describe("anonymisedNoteFields", () => {
  beforeEach(() => {
    vi.mocked(logger.warn).mockClear();
  });

  const path = "teams/t1/notes/n1";

  it("replaces only the fields that point at the user", () => {
    expect(anonymisedNoteFields("me", path, {authorId: "me", updatedBy: "me"})).toEqual({authorId: DELETED_USER, updatedBy: DELETED_USER});
    expect(anonymisedNoteFields("me", path, {authorId: "me", updatedBy: "other"})).toEqual({authorId: DELETED_USER});
    expect(anonymisedNoteFields("me", path, {authorId: "other", updatedBy: "me"})).toEqual({updatedBy: DELETED_USER});
    expect(logger.warn).not.toHaveBeenCalled();
  });

  it("logs a malformed note by path only and still anonymises the fields that name the user", () => {
    expect(anonymisedNoteFields("me", path, {authorId: "me", updatedBy: 42, title: "Secret"})).toEqual({authorId: DELETED_USER});
    expect(logger.warn).toHaveBeenCalledWith("note_refs_malformed", {path});
    expect(JSON.stringify(vi.mocked(logger.warn).mock.calls)).not.toMatch(/Secret|"me"/);
  });

  it("returns nothing to change for a malformed note that does not name the user", () => {
    expect(anonymisedNoteFields("me", path, undefined)).toEqual({});
    expect(anonymisedNoteFields("me", path, {updatedBy: "other"})).toEqual({});
  });
});
