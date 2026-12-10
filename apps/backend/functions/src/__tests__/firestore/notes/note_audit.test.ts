import {describe, expect, it} from "vitest";
import {AUDIT_ACTIONS, SYSTEM_ACTOR, UNKNOWN_ACTOR} from "../../../constants/audit_catalog";
import {auditDoc, auditFields} from "../../../firestore/logs/audit_emit";
import {actorFromAuthContext, noteAuditFor} from "../../../firestore/notes/note_audit";

const note = (updatedBy: string) => ({
  title: "Secret title",
  body: "Secret body",
  authorId: "author",
  updatedBy,
});

describe("actorFromAuthContext", () => {
  it("uses the signed-in uid for a create or update when it equals updatedBy", () => {
    expect(actorFromAuthContext("api_key", "uid-1", note("uid-1"))).toBe("uid-1");
    expect(actorFromAuthContext("app_user", "uid-2", note("uid-2"))).toBe("uid-2");
    expect(actorFromAuthContext("user", "uid-3", note("uid-3"))).toBe("uid-3");
  });

  it("uses the unknown actor for a user write whose uid differs from updatedBy or that has no updatedBy", () => {
    expect(actorFromAuthContext("api_key", "uid-1", note("uid-2"))).toBe(UNKNOWN_ACTOR);
    expect(actorFromAuthContext("api_key", "uid-1", {title: "No updatedBy"})).toBe(UNKNOWN_ACTOR);
    expect(actorFromAuthContext("api_key", "uid-1", null)).toBe(UNKNOWN_ACTOR);
  });

  it("uses the signed-in uid for a delete when it has the shape of a uid", () => {
    expect(actorFromAuthContext("api_key", "uid-1", undefined)).toBe("uid-1");
    expect(actorFromAuthContext("user", "uid-3", undefined)).toBe("uid-3");
  });

  it("uses the system actor for Admin SDK writes and deletes", () => {
    for (const authType of ["service_account", "system"]) {
      expect(actorFromAuthContext(authType, "sa@example.test", note("uid-1"))).toBe(SYSTEM_ACTOR);
      expect(actorFromAuthContext(authType, undefined, undefined)).toBe(SYSTEM_ACTOR);
    }
  });

  it("uses the unknown actor for unauthenticated, unrecognised and missing auth types", () => {
    for (const authType of ["unauthenticated", "unknown", "something_new", undefined]) {
      expect(actorFromAuthContext(authType, "uid-1", note("uid-1"))).toBe(UNKNOWN_ACTOR);
      expect(actorFromAuthContext(authType, "uid-1", undefined)).toBe(UNKNOWN_ACTOR);
    }
  });

  it("uses the unknown actor when a user write carries no usable id", () => {
    for (const authId of [undefined, "", "a/b", "x".repeat(129)]) {
      expect(actorFromAuthContext("api_key", authId, undefined)).toBe(UNKNOWN_ACTOR);
      expect(actorFromAuthContext("api_key", authId, note(authId ?? ""))).toBe(UNKNOWN_ACTOR);
    }
  });
});

describe("noteAuditFor", () => {
  it("maps a create, an update and a delete to their actions with the given actor", () => {
    expect(noteAuditFor("n1", "author", undefined, note("author"))).toEqual({action: AUDIT_ACTIONS.NOTE_CREATED, actorId: "author", targetId: "n1"});
    expect(noteAuditFor("n1", "editor", note("author"), note("editor"))).toEqual({action: AUDIT_ACTIONS.NOTE_UPDATED, actorId: "editor", targetId: "n1"});
    expect(noteAuditFor("n1", "deleter", note("editor"), undefined)).toEqual({action: AUDIT_ACTIONS.NOTE_DELETED, actorId: "deleter", targetId: "n1"});
  });

  it("records the deleter, not the last editor, on a delete", () => {
    expect(noteAuditFor("n1", "owner", note("editor"), undefined)?.actorId).toBe("owner");
  });

  it("returns null when nothing existed before or after", () => {
    expect(noteAuditFor("n1", SYSTEM_ACTOR, undefined, undefined)).toBeNull();
  });

  it("never carries note content", () => {
    const entry = noteAuditFor("n1", "author", undefined, note("author"));
    expect(JSON.stringify(entry)).not.toMatch(/Secret/);
  });
});

describe("audit document", () => {
  it("keeps only action, actorId and targetId plus the timestamp", () => {
    const leaky = {action: AUDIT_ACTIONS.NOTE_CREATED, actorId: "a", targetId: "t", title: "Secret"};
    expect(auditFields(leaky)).toEqual({action: AUDIT_ACTIONS.NOTE_CREATED, actorId: "a", targetId: "t"});
    expect(Object.keys(auditDoc(leaky)).sort()).toEqual(["action", "actorId", "at", "targetId"]);
  });
});
