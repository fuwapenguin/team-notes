import {beforeEach, describe, expect, it} from "vitest";
import {AUDIT_ACTIONS, DELETED_USER, SYSTEM_ACTOR, UNKNOWN_ACTOR} from "../../../../constants/audit_catalog";
import {onNoteWritten} from "../../../../firestore/notes/note_triggers";
import {auditEntries, auditLogPath, clearFirestore, db, fireWritten, noteData, seedTeam, teamPath, uniqueId} from "../../helpers/emulator.helper";

const asUser = (uid: string, id?: string) => ({id, authType: "api_key", authId: uid});

describe("onNoteWritten (online)", () => {
  beforeEach(async () => {
    await clearFirestore();
  });

  it("writes created, updated and deleted entries with ids only, the writer as actor and the deleter on a delete", async () => {
    const teamId = uniqueId("team");
    const noteId = uniqueId("note");
    const params = {teamId, noteId};
    await seedTeam(teamId, "owner-1", {"editor-1": "editor"});
    const created = noteData(noteId, "owner-1");
    const updated = {...created, title: "Changed private title", updatedBy: "editor-1"};

    await fireWritten(onNoteWritten, params, undefined, created, asUser("owner-1"));
    await fireWritten(onNoteWritten, params, created, updated, asUser("editor-1"));
    await fireWritten(onNoteWritten, params, updated, undefined, asUser("owner-1"));

    const entries = await auditEntries(teamId);
    const summary = entries.map((e) => `${String(e.action)}:${String(e.actorId)}:${String(e.targetId)}`).sort();
    expect(summary).toEqual([
      `${AUDIT_ACTIONS.NOTE_CREATED}:owner-1:${noteId}`,
      `${AUDIT_ACTIONS.NOTE_DELETED}:owner-1:${noteId}`,
      `${AUDIT_ACTIONS.NOTE_UPDATED}:editor-1:${noteId}`,
    ]);
    for (const entry of entries) {
      expect(Object.keys(entry).sort()).toEqual(["action", "actorId", "at", "targetId"]);
      expect(JSON.stringify(entry)).not.toMatch(/Private|title|body/i);
    }
  });

  it("records the system actor for a write without a signed-in user", async () => {
    const teamId = uniqueId("team");
    await seedTeam(teamId, "owner-3");

    await fireWritten(onNoteWritten, {teamId, noteId: "n1"}, noteData("n1", "owner-3"), {...noteData("n1", "owner-3"), updatedBy: DELETED_USER});

    expect(await auditEntries(teamId)).toEqual([expect.objectContaining({action: AUDIT_ACTIONS.NOTE_UPDATED, actorId: SYSTEM_ACTOR, targetId: "n1"})]);
  });

  it("records the unknown actor when the signed-in uid does not match updatedBy or the auth type is not recognised", async () => {
    const teamId = uniqueId("team");
    await seedTeam(teamId, "owner-5");

    await fireWritten(onNoteWritten, {teamId, noteId: "n1"}, undefined, noteData("n1", "owner-5"), asUser("someone-else"));
    await fireWritten(onNoteWritten, {teamId, noteId: "n2"}, noteData("n2", "owner-5"), undefined, {authType: "unauthenticated"});

    const actors = (await auditEntries(teamId)).map((e) => `${String(e.action)}:${String(e.actorId)}`).sort();
    expect(actors).toEqual([`${AUDIT_ACTIONS.NOTE_CREATED}:${UNKNOWN_ACTOR}`, `${AUDIT_ACTIONS.NOTE_DELETED}:${UNKNOWN_ACTOR}`]);
  });

  it("writes one entry, keyed by the event id, when the same event is delivered twice", async () => {
    const teamId = uniqueId("team");
    await seedTeam(teamId, "owner-4");
    const event = asUser("owner-4", uniqueId("event"));

    await fireWritten(onNoteWritten, {teamId, noteId: "n1"}, undefined, noteData("n1", "owner-4"), event);
    await fireWritten(onNoteWritten, {teamId, noteId: "n1"}, undefined, noteData("n1", "owner-4"), event);

    const snap = await db.collection(auditLogPath(teamId)).get();
    expect(snap.docs.map((doc) => doc.id)).toEqual([event.id]);
  });

  it("writes nothing once the team is gone, so a cascade leaves no orphan audit log", async () => {
    const teamId = uniqueId("team");
    await seedTeam(teamId, "owner-2");
    await db.doc(teamPath(teamId)).delete();

    await fireWritten(onNoteWritten, {teamId, noteId: "n1"}, noteData("n1", "owner-2"), undefined, asUser("owner-2"));

    expect(await auditEntries(teamId)).toEqual([]);
  });
});
