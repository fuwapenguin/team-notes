import {afterAll, beforeAll, beforeEach, describe, it} from "vitest";
import {RulesTestEnvironment} from "@firebase/rules-unit-testing";
import {collection, deleteDoc, doc, getDoc, getDocs, query, serverTimestamp, setDoc, updateDoc, where} from "firebase/firestore";
import {COLLECTIONS} from "../../constants/firestore_collections";
import {bootRulesTestEnv, expectAllowed, expectDenied, firestoreAs, PAST, seedDocs, teamSeed, unverifiedFirestoreAs} from "./helpers";

describe("firestore.rules: teams/{teamId}", () => {
  let env: RulesTestEnvironment;
  const as = (uid: string | null) => firestoreAs(env, uid);
  const teamDoc = (uid: string | null, id: string) => doc(as(uid), COLLECTIONS.TEAMS, id);
  const unverifiedTeamDoc = (uid: string, id: string, withoutClaim = false) => doc(unverifiedFirestoreAs(env, uid, withoutClaim), COLLECTIONS.TEAMS, id);
  const newTeam = (uid: string, overrides: Record<string, unknown> = {}) => ({
    name: "Team",
    ownerId: uid,
    memberIds: [uid],
    roles: {[uid]: "owner"},
    createdAt: serverTimestamp(),
    ...overrides,
  });

  beforeAll(async () => {
    env = await bootRulesTestEnv("demo-rules-teams");
  });

  beforeEach(async () => {
    await env.clearFirestore();
    await seedDocs(env, {
      [`${COLLECTIONS.TEAMS}/shared`]: teamSeed("Shared"),
      [`${COLLECTIONS.TEAMS}/solo`]: {name: "Solo", ownerId: "owner", memberIds: ["owner"], roles: {owner: "owner"}, createdAt: PAST},
    });
  });

  afterAll(async () => {
    await env.cleanup();
  });

  describe("create", () => {
    it("allows a signed-in user to create a team they own", async () => {
      await expectAllowed(setDoc(teamDoc("ann", "new"), newTeam("ann")));
    });

    it("denies an unauthenticated create", async () => {
      await expectDenied(setDoc(teamDoc(null, "new"), newTeam("ann")));
    });

    it("denies a caller whose email is not verified, or whose token has no email_verified claim", async () => {
      await expectDenied(setDoc(unverifiedTeamDoc("ann", "new"), newTeam("ann")));
      await expectDenied(setDoc(unverifiedTeamDoc("ann", "new", true), newTeam("ann")));
    });

    it("denies an ownerId that is not the caller", async () => {
      await expectDenied(setDoc(teamDoc("ann", "new"), newTeam("bob")));
    });

    it("denies extra members at create", async () => {
      await expectDenied(setDoc(teamDoc("ann", "new"), newTeam("ann", {memberIds: ["ann", "bob"]})));
    });

    it("denies roles other than {caller: owner}", async () => {
      await expectDenied(setDoc(teamDoc("ann", "new"), newTeam("ann", {roles: {ann: "editor"}})));
      await expectDenied(setDoc(teamDoc("ann", "new"), newTeam("ann", {roles: {ann: "owner", bob: "viewer"}})));
    });

    it("denies extra fields", async () => {
      await expectDenied(setDoc(teamDoc("ann", "new"), newTeam("ann", {plan: "pro"})));
    });

    it("denies an empty or too long name", async () => {
      await expectDenied(setDoc(teamDoc("ann", "new"), newTeam("ann", {name: ""})));
      await expectDenied(setDoc(teamDoc("ann", "new"), newTeam("ann", {name: "x".repeat(81)})));
    });

    it("denies a createdAt that is not request.time", async () => {
      await expectDenied(setDoc(teamDoc("ann", "new"), newTeam("ann", {createdAt: PAST})));
    });
  });

  describe("read", () => {
    it("allows every member to read the team", async () => {
      for (const uid of ["owner", "editor", "viewer"]) {
        await expectAllowed(getDoc(teamDoc(uid, "shared")));
      }
    });

    it("allows a member to list their teams", async () => {
      await expectAllowed(getDocs(query(collection(as("viewer"), COLLECTIONS.TEAMS), where("memberIds", "array-contains", "viewer"))));
    });

    it("denies an outsider and an unauthenticated read", async () => {
      await expectDenied(getDoc(teamDoc("outsider", "shared")));
      await expectDenied(getDoc(teamDoc(null, "shared")));
    });

    it("still lets a member whose email is not verified read the team", async () => {
      await expectAllowed(getDoc(unverifiedTeamDoc("viewer", "shared")));
    });

    it("denies listing all teams", async () => {
      await expectDenied(getDocs(collection(as("outsider"), COLLECTIONS.TEAMS)));
    });
  });

  describe("update", () => {
    it("allows the owner to rename the team", async () => {
      await expectAllowed(updateDoc(teamDoc("owner", "shared"), {name: "Renamed"}));
    });

    it("denies a rename by an owner whose email is not verified", async () => {
      await expectDenied(updateDoc(unverifiedTeamDoc("owner", "shared"), {name: "Renamed"}));
      await expectDenied(updateDoc(unverifiedTeamDoc("owner", "shared", true), {name: "Renamed"}));
    });

    it("denies an invalid name from the owner", async () => {
      await expectDenied(updateDoc(teamDoc("owner", "shared"), {name: ""}));
      await expectDenied(updateDoc(teamDoc("owner", "shared"), {name: "x".repeat(81)}));
      await expectDenied(updateDoc(teamDoc("owner", "shared"), {name: 42}));
    });

    it("allows a name of exactly 80 characters", async () => {
      await expectAllowed(updateDoc(teamDoc("owner", "shared"), {name: "x".repeat(80)}));
    });

    it("denies the owner changing membership, roles, ownerId or createdAt", async () => {
      await expectDenied(updateDoc(teamDoc("owner", "shared"), {memberIds: ["owner", "editor", "viewer", "x"]}));
      await expectDenied(updateDoc(teamDoc("owner", "shared"), {"roles.viewer": "editor"}));
      await expectDenied(updateDoc(teamDoc("owner", "shared"), {ownerId: "editor"}));
      await expectDenied(updateDoc(teamDoc("owner", "shared"), {createdAt: serverTimestamp()}));
    });

    it("denies a non-owner update", async () => {
      await expectDenied(updateDoc(teamDoc("editor", "shared"), {name: "Mine now"}));
      await expectDenied(updateDoc(teamDoc("viewer", "shared"), {name: "Mine now"}));
      await expectDenied(updateDoc(teamDoc("outsider", "shared"), {name: "Mine now"}));
    });

    it("denies an unauthenticated update", async () => {
      await expectDenied(updateDoc(teamDoc(null, "shared"), {name: "Anyone"}));
    });
  });

  describe("delete", () => {
    it("allows the owner to delete a team they are the only member of", async () => {
      await expectAllowed(deleteDoc(teamDoc("owner", "solo")));
    });

    it("denies the delete when the owner's email is not verified", async () => {
      await expectDenied(deleteDoc(unverifiedTeamDoc("owner", "solo")));
      await expectDenied(deleteDoc(unverifiedTeamDoc("owner", "solo", true)));
    });

    it("denies the owner deleting a team that has other members", async () => {
      await expectDenied(deleteDoc(teamDoc("owner", "shared")));
    });

    it("denies a non-owner delete", async () => {
      await expectDenied(deleteDoc(teamDoc("editor", "shared")));
      await expectDenied(deleteDoc(teamDoc("viewer", "shared")));
      await expectDenied(deleteDoc(teamDoc("outsider", "solo")));
    });

    it("denies an unauthenticated delete", async () => {
      await expectDenied(deleteDoc(teamDoc(null, "solo")));
    });
  });
});
