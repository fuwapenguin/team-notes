import {Timestamp} from "firebase-admin/firestore";
import {beforeEach, describe, expect, it} from "vitest";
import {AUDIT_ACTIONS} from "../../../../constants/audit_catalog";
import {COLLECTIONS} from "../../../../constants/firestore_collections";
import {ERROR_CODES} from "../../../../constants/tn_error_codes";
import {addMember, removeMember} from "../../../../firestore/team/member_functions";
import {
  auditEntries,
  auth,
  callAs,
  clearAuth,
  clearFirestore,
  createProfiledUser,
  createUser,
  db,
  seedTeam,
  teamPath,
  uniqueId,
} from "../../helpers/emulator.helper";

const refusal = (status: string, code: string) => ({code: status, details: expect.objectContaining({code})});

describe("addMember (online)", () => {
  beforeEach(async () => {
    await Promise.all([clearFirestore(), clearAuth()]);
  });

  it("lets the owner add a user by email and writes member.added", async () => {
    const [owner, bob] = await Promise.all([createProfiledUser("owner"), createProfiledUser("bob")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid);

    const result = await callAs(addMember, {teamId, email: bob.email.toUpperCase(), role: "editor"}, owner);

    expect(result).toEqual({uid: bob.uid, role: "editor"});
    const team = (await db.doc(teamPath(teamId)).get()).data();
    expect(team?.memberIds).toEqual([owner.uid, bob.uid]);
    expect(team?.roles).toEqual({[owner.uid]: "owner", [bob.uid]: "editor"});
    const entries = await auditEntries(teamId);
    expect(entries).toHaveLength(1);
    expect(entries[0]).toMatchObject({action: AUDIT_ACTIONS.MEMBER_ADDED, actorId: owner.uid, targetId: bob.uid});
  });

  it("denies a caller who is not the owner", async () => {
    const [owner, editor, carol] = await Promise.all([createProfiledUser("owner"), createProfiledUser("editor"), createProfiledUser("carol")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid, {[editor.uid]: "editor"});

    await expect(callAs(addMember, {teamId, email: carol.email, role: "viewer"}, editor)).rejects.toMatchObject(
      refusal("permission-denied", ERROR_CODES.TN_NOT_TEAM_OWNER),
    );
    expect((await db.doc(teamPath(teamId)).get()).data()?.memberIds).toEqual([owner.uid, editor.uid]);
  });

  it("returns not-found for an unknown email", async () => {
    const owner = await createProfiledUser("owner");
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid);

    await expect(callAs(addMember, {teamId, email: "nobody@example.test", role: "viewer"}, owner)).rejects.toMatchObject(
      refusal("not-found", ERROR_CODES.TN_USER_NOT_FOUND),
    );
  });

  it("refuses a user whose profile is already gone, as during deleteMyAccount before the sign-in is deleted", async () => {
    const [owner, leaving] = await Promise.all([createProfiledUser("owner"), createProfiledUser("leaving")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid);
    await db.doc(`${COLLECTIONS.USERS}/${leaving.uid}`).delete();

    await expect(callAs(addMember, {teamId, email: leaving.email, role: "editor", opId: "op-add-00000005"}, owner)).rejects.toMatchObject(
      refusal("not-found", ERROR_CODES.TN_USER_NOT_FOUND),
    );
    expect((await db.doc(teamPath(teamId)).get()).data()?.memberIds).toEqual([owner.uid]);
    expect(await auditEntries(teamId)).toEqual([]);
    expect((await db.collection(COLLECTIONS.IDEMPOTENCY_KEYS).get()).size).toBe(0);
  });

  it("refuses a user who has not verified their email, and changes nothing", async () => {
    const [owner, unverified] = await Promise.all([createProfiledUser("owner"), createProfiledUser("unverified", false)]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid);

    await expect(callAs(addMember, {teamId, email: unverified.email, role: "viewer"}, owner)).rejects.toMatchObject(
      refusal("failed-precondition", ERROR_CODES.TN_USER_NOT_VERIFIED),
    );
    expect((await db.doc(teamPath(teamId)).get()).data()?.memberIds).toEqual([owner.uid]);
    expect(await auditEntries(teamId)).toEqual([]);
  });

  it("replays a retry from the stored result even after the added user's sign-in is gone", async () => {
    const [owner, bob] = await Promise.all([createProfiledUser("owner"), createProfiledUser("bob")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid);
    const request = {teamId, email: bob.email, role: "editor", opId: "op-add-00000003"};
    await callAs(addMember, request, owner);
    await auth.deleteUser(bob.uid);

    expect(await callAs(addMember, request, owner)).toEqual({uid: bob.uid, role: "editor"});
    expect(await auditEntries(teamId)).toHaveLength(1);
  });

  it("treats a stored key past expiresAt as absent", async () => {
    const [owner, bob, carol] = await Promise.all([createProfiledUser("owner"), createProfiledUser("bob"), createProfiledUser("carol")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid);
    await callAs(addMember, {teamId, email: bob.email, role: "viewer", opId: "op-add-00000004"}, owner);
    const keys = await db.collection(COLLECTIONS.IDEMPOTENCY_KEYS).get();
    expect(keys.size).toBe(1);
    await keys.docs[0].ref.update({expiresAt: Timestamp.fromMillis(Date.now() - 1000)});

    expect(await callAs(addMember, {teamId, email: carol.email, role: "viewer", opId: "op-add-00000004"}, owner)).toEqual({uid: carol.uid, role: "viewer"});
    expect((await db.doc(teamPath(teamId)).get()).data()?.memberIds).toEqual([owner.uid, bob.uid, carol.uid]);
  });

  it("rejects invalid input and anonymous callers", async () => {
    const owner = await createProfiledUser("owner");
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid);

    await expect(callAs(addMember, {teamId, email: "not-an-email", role: "viewer"}, owner)).rejects.toMatchObject(
      refusal("invalid-argument", ERROR_CODES.TN_VALIDATION_ERROR),
    );
    await expect(callAs(addMember, {teamId, email: owner.email, role: "owner"}, owner)).rejects.toMatchObject(
      refusal("invalid-argument", ERROR_CODES.TN_VALIDATION_ERROR),
    );
    await expect(callAs(addMember, {teamId, email: owner.email, role: "viewer"})).rejects.toMatchObject(
      refusal("unauthenticated", ERROR_CODES.TN_UNAUTHENTICATED),
    );
  });

  it("replays a retried call with the same operation id without a second change", async () => {
    const [owner, bob] = await Promise.all([createProfiledUser("owner"), createProfiledUser("bob")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid);
    const request = {teamId, email: bob.email, role: "viewer", opId: "op-add-00000001"};

    const results = await Promise.all([callAs(addMember, request, owner), callAs(addMember, request, owner)]);
    const again = await callAs(addMember, request, owner);

    expect(results).toEqual([
      {uid: bob.uid, role: "viewer"},
      {uid: bob.uid, role: "viewer"},
    ]);
    expect(again).toEqual({uid: bob.uid, role: "viewer"});
    expect((await db.doc(teamPath(teamId)).get()).data()?.memberIds).toEqual([owner.uid, bob.uid]);
    expect(await auditEntries(teamId)).toHaveLength(1);
  });

  it("refuses an operation id reused for another request", async () => {
    const [owner, bob, carol] = await Promise.all([createProfiledUser("owner"), createProfiledUser("bob"), createProfiledUser("carol")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid);
    await callAs(addMember, {teamId, email: bob.email, role: "viewer", opId: "op-add-00000002"}, owner);

    await expect(callAs(addMember, {teamId, email: carol.email, role: "viewer", opId: "op-add-00000002"}, owner)).rejects.toMatchObject(
      refusal("failed-precondition", ERROR_CODES.TN_IDEMPOTENCY_KEY_REUSED),
    );
    expect((await db.doc(teamPath(teamId)).get()).data()?.memberIds).toEqual([owner.uid, bob.uid]);
  });
});

describe("removeMember (online)", () => {
  beforeEach(async () => {
    await Promise.all([clearFirestore(), clearAuth()]);
  });

  it("lets the owner remove a member and writes member.removed", async () => {
    const [owner, bob] = await Promise.all([createUser("owner"), createUser("bob")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid, {[bob.uid]: "viewer"});

    expect(await callAs(removeMember, {teamId, uid: bob.uid}, owner)).toEqual({removed: bob.uid});

    const team = (await db.doc(teamPath(teamId)).get()).data();
    expect(team?.memberIds).toEqual([owner.uid]);
    expect(team?.roles).toEqual({[owner.uid]: "owner"});
    const entries = await auditEntries(teamId);
    expect(entries).toHaveLength(1);
    expect(entries[0]).toMatchObject({action: AUDIT_ACTIONS.MEMBER_REMOVED, actorId: owner.uid, targetId: bob.uid});
  });

  it("lets a member remove themself", async () => {
    const [owner, bob] = await Promise.all([createUser("owner"), createUser("bob")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid, {[bob.uid]: "editor"});

    expect(await callAs(removeMember, {teamId, uid: bob.uid}, bob)).toEqual({removed: bob.uid});
    expect((await db.doc(teamPath(teamId)).get()).data()?.memberIds).toEqual([owner.uid]);
  });

  it("never removes the owner", async () => {
    const [owner, bob] = await Promise.all([createUser("owner"), createUser("bob")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid, {[bob.uid]: "editor"});

    await expect(callAs(removeMember, {teamId, uid: owner.uid}, owner)).rejects.toMatchObject(
      refusal("failed-precondition", ERROR_CODES.TN_CANNOT_REMOVE_OWNER),
    );
    await expect(callAs(removeMember, {teamId, uid: owner.uid}, bob)).rejects.toMatchObject(refusal("permission-denied", ERROR_CODES.TN_REMOVE_NOT_ALLOWED));
  });

  it("denies a member removing someone else, an outsider and an invalid team id", async () => {
    const [owner, bob, carol, outsider] = await Promise.all([createUser("owner"), createUser("bob"), createUser("carol"), createUser("out")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid, {[bob.uid]: "editor", [carol.uid]: "viewer"});

    await expect(callAs(removeMember, {teamId, uid: carol.uid}, bob)).rejects.toMatchObject(refusal("permission-denied", ERROR_CODES.TN_REMOVE_NOT_ALLOWED));
    await expect(callAs(removeMember, {teamId, uid: carol.uid}, outsider)).rejects.toMatchObject(
      refusal("permission-denied", ERROR_CODES.TN_REMOVE_NOT_ALLOWED),
    );
    await expect(callAs(removeMember, {teamId: "", uid: carol.uid}, owner)).rejects.toMatchObject(refusal("invalid-argument", ERROR_CODES.TN_VALIDATION_ERROR));
  });

  it("replays a retried removal instead of reporting the member as gone", async () => {
    const [owner, bob] = await Promise.all([createUser("owner"), createUser("bob")]);
    const teamId = uniqueId("team");
    await seedTeam(teamId, owner.uid, {[bob.uid]: "viewer"});
    const request = {teamId, uid: bob.uid, opId: "op-remove-00000001"};

    expect(await callAs(removeMember, request, owner)).toEqual({removed: bob.uid});
    expect(await callAs(removeMember, request, owner)).toEqual({removed: bob.uid});
    expect(await auditEntries(teamId)).toHaveLength(1);
    await expect(callAs(removeMember, {teamId, uid: bob.uid}, owner)).rejects.toMatchObject(refusal("not-found", ERROR_CODES.TN_MEMBER_NOT_FOUND));
  });
});
