import {beforeEach, describe, expect, it} from "vitest";
import {AUDIT_ACTIONS} from "../../../../constants/audit_catalog";
import {onTeamDeleted} from "../../../../firestore/team/team_triggers";
import {auditLogPath, clearFirestore, db, fireDeleted, notesPath, seedNote, seedTeam, teamPath, uniqueId} from "../../helpers/emulator.helper";

describe("onTeamDeleted (online)", () => {
  beforeEach(async () => {
    await clearFirestore();
  });

  it("deletes the notes and auditLog subcollections and leaves other teams alone", async () => {
    const teamId = uniqueId("team");
    const otherId = uniqueId("other");
    await Promise.all([seedTeam(teamId, "owner-2"), seedTeam(otherId, "owner-3")]);
    await Promise.all([seedNote(teamId, "n1", "owner-2"), seedNote(teamId, "n2", "owner-2"), seedNote(otherId, "n3", "owner-3")]);
    await db.doc(`${auditLogPath(teamId)}/e1`).set({action: AUDIT_ACTIONS.NOTE_CREATED, actorId: "owner-2", targetId: "n1", at: new Date()});
    await db.doc(teamPath(teamId)).delete();

    await fireDeleted(onTeamDeleted, {teamId});

    expect((await db.collection(notesPath(teamId)).get()).empty).toBe(true);
    expect((await db.collection(auditLogPath(teamId)).get()).empty).toBe(true);
    expect((await db.collection(notesPath(otherId)).get()).size).toBe(1);
  });
});
