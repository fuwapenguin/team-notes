import {TeamDoc} from "../../schemas/team_schemas";

export function teamFixture(overrides: Partial<TeamDoc> = {}): TeamDoc {
  return {
    name: "Team",
    ownerId: "owner",
    memberIds: ["owner", "editor", "viewer"],
    roles: {owner: "owner", editor: "editor", viewer: "viewer"},
    ...overrides,
  };
}
