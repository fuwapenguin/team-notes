import {Timestamp} from "firebase-admin/firestore";
import {logger} from "firebase-functions/v2";
import {beforeEach, describe, expect, it} from "vitest";
import {leaveAndDeleteTeams} from "../../../auth/account_erasure";
import {deleteMyAccount, exportMyData} from "../../../auth/user_auth";
import {AUDIT_ACTIONS, DELETED_USER, SYSTEM_ACTOR} from "../../../constants/audit_catalog";
import {COLLECTIONS} from "../../../constants/firestore_collections";
import {ERROR_CODES} from "../../../constants/tn_error_codes";
import {onTeamDeleted} from "../../../firestore/team/team_triggers";
import {
  auditEntries,
  auditLogPath,
  auth,
  callAs,
  clearAuth,
  clearFirestore,
  createUser,
  db,
  fireDeleted,
  notesPath,
  seedNote,
  seedProfile,
  seedTeam,
  teamPath,
  uniqueId,
} from "../helpers/emulator.helper";

const refusal = (status: string, code: string) => ({code: status, details: expect.objectContaining({code})});
const userPath = (uid: string) => `${COLLECTIONS.USERS}/${uid}`;

describe("exportMyData (online)", () => {
  beforeEach(async () => {
    await Promise.all([clearFirestore(), clearAuth()]);
  });

  it("returns the caller's profile, teams, and from those teams the notes they wrote or last edited and their audit entries", async () => {
    const [alice, bob] = await Promise.all([createUser("alice"), createUser("bob")]);
    await Promise.all([seedProfile(alice), seedProfile(bob)]);
    const shared = uniqueId("shared");
    const bobsOnly = uniqueId("bobs");
    const left = uniqueId("left");
    await seedTeam(shared, bob.uid, {[alice.uid]: "editor"});
    await seedTeam(bobsOnly, bob.uid);
    await seedTeam(left, bob.uid);
    await Promise.all([
      seedNote(shared, "alice-note", alice.uid),
      seedNote(shared, "bob-note-alice-edited", bob.uid, alice.uid),
      seedNote(shared, "bob-note", bob.uid),
      seedNote(bobsOnly, "bob-private", bob.uid),
      seedNote(left, "alice-old-note", alice.uid),
      db.doc(`${auditLogPath(shared)}/by-alice`).set({action: AUDIT_ACTIONS.NOTE_CREATED, actorId: alice.uid, targetId: "alice-note", at: Timestamp.now()}),
      db.doc(`${auditLogPath(shared)}/by-bob`).set({action: AUDIT_ACTIONS.MEMBER_ADDED, actorId: bob.uid, targetId: alice.uid, at: Timestamp.now()}),
      db.doc(`${auditLogPath(left)}/old`).set({action: AUDIT_ACTIONS.NOTE_CREATED, actorId: alice.uid, targetId: "alice-old-note", at: Timestamp.now()}),
    ]);

    const data = await callAs<Record<string, unknown>>(exportMyData, {}, alice);

    expect(data.uid).toBe(alice.uid);
    expect(data.profile).toMatchObject({email: alice.email, displayName: `Name ${alice.uid}`});
    expect(data.teams).toEqual([{teamId: shared, name: `Team ${shared}`, role: "editor"}]);
    const notes = data.notes as Array<Record<string, unknown>>;
    expect(notes.map((note) => note.noteId).sort()).toEqual(["alice-note", "bob-note-alice-edited"]);
    expect(notes.find((note) => note.noteId === "alice-note")).toMatchObject({
      teamId: shared,
      title: "Private title alice-note",
      body: "Private body alice-note",
    });
    expect(data.auditEntries).toEqual([
      {teamId: shared, entryId: "by-alice", action: AUDIT_ACTIONS.NOTE_CREATED, targetId: "alice-note", at: expect.any(String)},
    ]);
    const serialized = JSON.stringify(data);
    expect(serialized).not.toContain(bob.email);
    expect(serialized).not.toContain(bob.uid);
    expect(serialized).not.toContain(bobsOnly);
    expect(serialized).not.toContain(left);
  });

  it("rejects anonymous callers and unexpected input", async () => {
    const alice = await createUser("alice");
    await expect(callAs(exportMyData, {})).rejects.toMatchObject(refusal("unauthenticated", ERROR_CODES.TN_UNAUTHENTICATED));
    await expect(callAs(exportMyData, {uid: "someone-else"}, alice)).rejects.toMatchObject(refusal("invalid-argument", ERROR_CODES.TN_VALIDATION_ERROR));
  });
});

describe("deleteMyAccount (online)", () => {
  beforeEach(async () => {
    await Promise.all([clearFirestore(), clearAuth()]);
  });

  it("refuses while the caller owns a team with other members, and changes nothing", async () => {
    const [alice, bob] = await Promise.all([createUser("alice"), createUser("bob")]);
    await seedProfile(alice);
    const teamId = uniqueId("team");
    await seedTeam(teamId, alice.uid, {[bob.uid]: "viewer"});

    await expect(callAs(deleteMyAccount, {}, alice)).rejects.toMatchObject({
      ...refusal("failed-precondition", ERROR_CODES.TN_OWNS_TEAM_WITH_MEMBERS),
      details: expect.objectContaining({teamIds: [teamId]}),
    });

    expect((await db.doc(userPath(alice.uid)).get()).exists).toBe(true);
    expect((await db.doc(teamPath(teamId)).get()).exists).toBe(true);
    await expect(auth.getUser(alice.uid)).resolves.toBeTruthy();
  });

  it("deletes solo teams, leaves other teams, anonymises notes and deletes the profile and sign-in", async () => {
    const [carol, dave] = await Promise.all([createUser("carol"), createUser("dave")]);
    await Promise.all([seedProfile(carol), seedProfile(dave)]);
    const solo = uniqueId("solo");
    const daves = uniqueId("daves");
    await seedTeam(solo, carol.uid);
    await seedTeam(daves, dave.uid, {[carol.uid]: "editor"});
    await Promise.all([
      seedNote(solo, "solo-note", carol.uid),
      seedNote(daves, "carol-note", carol.uid),
      seedNote(daves, "dave-note", dave.uid, carol.uid),
      seedNote(daves, "dave-only", dave.uid),
    ]);

    const result = await callAs(deleteMyAccount, {}, carol);

    expect(result).toEqual({deletedTeams: 1, leftTeams: 1, anonymisedNotes: 2});
    expect((await db.doc(userPath(carol.uid)).get()).exists).toBe(false);
    await expect(auth.getUser(carol.uid)).rejects.toMatchObject({code: "auth/user-not-found"});

    expect((await db.doc(teamPath(solo)).get()).exists).toBe(false);
    expect((await db.doc(`${notesPath(solo)}/solo-note`).get()).data()).toMatchObject({authorId: carol.uid});
    await fireDeleted(onTeamDeleted, {teamId: solo});
    expect((await db.collection(notesPath(solo)).get()).empty).toBe(true);

    const team = (await db.doc(teamPath(daves)).get()).data();
    expect(team?.memberIds).toEqual([dave.uid]);
    expect(team?.roles).toEqual({[dave.uid]: "owner"});

    const notes = await db.collection(notesPath(daves)).get();
    const byId = Object.fromEntries(notes.docs.map((doc) => [doc.id, doc.data()]));
    expect(byId["carol-note"]).toMatchObject({authorId: DELETED_USER, updatedBy: DELETED_USER, title: "Private title carol-note"});
    expect(byId["dave-note"]).toMatchObject({authorId: dave.uid, updatedBy: DELETED_USER});
    expect(byId["dave-only"]).toMatchObject({authorId: dave.uid, updatedBy: dave.uid});

    const remaining = await db.collectionGroup(COLLECTIONS.TEAM_NOTES_SUBCOLLECTION).where("authorId", "==", carol.uid).get();
    expect(remaining.empty).toBe(true);

    const entries = await auditEntries(daves);
    expect(entries).toEqual([expect.objectContaining({action: AUDIT_ACTIONS.MEMBER_REMOVED, actorId: SYSTEM_ACTOR, targetId: DELETED_USER})]);
  });

  it("replaces the uid in every audit entry that names the user, and leaves note targets and other users alone", async () => {
    const [frank, gina] = await Promise.all([createUser("frank"), createUser("gina")]);
    const ginas = uniqueId("ginas");
    const other = uniqueId("other");
    await seedTeam(ginas, gina.uid, {[frank.uid]: "editor"});
    await seedTeam(other, gina.uid);
    const entry = (action: string, actorId: string, targetId: string) => ({action, actorId, targetId, at: Timestamp.now()});
    await Promise.all([
      db.doc(`${auditLogPath(ginas)}/added`).set(entry(AUDIT_ACTIONS.MEMBER_ADDED, gina.uid, frank.uid)),
      db.doc(`${auditLogPath(ginas)}/wrote`).set(entry(AUDIT_ACTIONS.NOTE_CREATED, frank.uid, "n1")),
      db.doc(`${auditLogPath(ginas)}/note-named-like-uid`).set(entry(AUDIT_ACTIONS.NOTE_UPDATED, gina.uid, frank.uid)),
      db.doc(`${auditLogPath(other)}/old-removal`).set(entry(AUDIT_ACTIONS.MEMBER_REMOVED, frank.uid, frank.uid)),
      db.doc(`${auditLogPath(other)}/gina`).set(entry(AUDIT_ACTIONS.NOTE_CREATED, gina.uid, "n2")),
    ]);

    await callAs(deleteMyAccount, {}, frank);

    const byId = async (teamId: string) => Object.fromEntries((await db.collection(auditLogPath(teamId)).get()).docs.map((doc) => [doc.id, doc.data()]));
    const inGinas = await byId(ginas);
    const inOther = await byId(other);
    expect(inGinas.added).toMatchObject({actorId: gina.uid, targetId: DELETED_USER});
    expect(inGinas.wrote).toMatchObject({actorId: DELETED_USER, targetId: "n1"});
    expect(inGinas["note-named-like-uid"]).toMatchObject({actorId: gina.uid, targetId: frank.uid});
    expect(inOther["old-removal"]).toMatchObject({actorId: DELETED_USER, targetId: DELETED_USER});
    expect(inOther.gina).toMatchObject({actorId: gina.uid, targetId: "n2"});
    const leftEntries = Object.entries(inGinas).filter(([id]) => !["added", "wrote", "note-named-like-uid"].includes(id));
    expect(leftEntries.map(([, data]) => data)).toEqual([expect.objectContaining({action: AUDIT_ACTIONS.MEMBER_REMOVED, targetId: DELETED_USER})]);

    const audit = db.collectionGroup(COLLECTIONS.TEAM_AUDIT_LOG_SUBCOLLECTION);
    const [asActor, asTarget] = await Promise.all([audit.where("actorId", "==", frank.uid).get(), audit.where("targetId", "==", frank.uid).get()]);
    expect(asActor.empty).toBe(true);
    expect(asTarget.docs.map((doc) => doc.id)).toEqual(["note-named-like-uid"]);
  });

  it("anonymises a note whose author fields are malformed, logs its path and counts only notes it changed", async () => {
    const [hank, ivy] = await Promise.all([createUser("hank"), createUser("ivy")]);
    const ivys = uniqueId("ivys");
    await seedTeam(ivys, ivy.uid, {[hank.uid]: "editor"});
    await Promise.all([
      db.doc(`${notesPath(ivys)}/malformed`).set({title: "t", body: "b", authorId: hank.uid, updatedBy: 42}),
      seedNote(ivys, "fine", hank.uid),
    ]);

    expect(await callAs(deleteMyAccount, {}, hank)).toEqual({deletedTeams: 0, leftTeams: 1, anonymisedNotes: 2});

    expect((await db.doc(`${notesPath(ivys)}/malformed`).get()).data()).toMatchObject({authorId: DELETED_USER, updatedBy: 42});
    expect(logger.warn).toHaveBeenCalledWith("note_refs_malformed", {path: `${notesPath(ivys)}/malformed`});
  });

  it("removes the user again from a team they were added to after the first pass", async () => {
    const [jill, kate] = await Promise.all([createUser("jill"), createUser("kate")]);
    const kates = uniqueId("kates");
    await seedTeam(kates, kate.uid, {[jill.uid]: "viewer"});
    await auth.deleteUser(jill.uid);

    const plan = await leaveAndDeleteTeams(db, jill.uid, DELETED_USER);

    expect(plan.leaveTeams.map(({id}) => id)).toEqual([kates]);
    expect((await db.doc(teamPath(kates)).get()).data()?.memberIds).toEqual([kate.uid]);
    expect(await auditEntries(kates)).toEqual([expect.objectContaining({action: AUDIT_ACTIONS.MEMBER_REMOVED, actorId: SYSTEM_ACTOR, targetId: DELETED_USER})]);
  });

  it("completes when run again after the sign-in is already gone", async () => {
    const erin = await createUser("erin");
    await seedProfile(erin);
    await auth.deleteUser(erin.uid);

    expect(await callAs(deleteMyAccount, {}, erin)).toEqual({deletedTeams: 0, leftTeams: 0, anonymisedNotes: 0});
    expect((await db.doc(userPath(erin.uid)).get()).exists).toBe(false);
  });

  it("rejects anonymous callers", async () => {
    await expect(callAs(deleteMyAccount, {})).rejects.toMatchObject(refusal("unauthenticated", ERROR_CODES.TN_UNAUTHENTICATED));
  });
});
