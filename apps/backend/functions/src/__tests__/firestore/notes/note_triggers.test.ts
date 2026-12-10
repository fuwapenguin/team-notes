import {getFirestore} from "firebase-admin/firestore";
import {logger} from "firebase-functions/v2";
import {beforeEach, describe, expect, it, vi} from "vitest";
import {onNoteWritten} from "../../../firestore/notes/note_triggers";

type Event = {id: string; authType: string; authId?: string; params: {teamId: string; noteId: string}; data: unknown};
const fire = (event: Event): Promise<void> => (onNoteWritten as unknown as (event: Event) => Promise<void>)(event);
const db = vi.mocked(getFirestore());

const docRef = {collection: vi.fn(() => ({doc: vi.fn(() => ({}))}))};
const created: Event = {
  id: "event-1",
  authType: "api_key",
  authId: "u1",
  params: {teamId: "t1", noteId: "n1"},
  data: {before: {exists: false}, after: {exists: true, data: () => ({authorId: "u1", updatedBy: "u1"})}},
};

describe("onNoteWritten actor", () => {
  beforeEach(() => {
    db.collection.mockReset().mockReturnValue({doc: vi.fn(() => docRef)} as never);
    db.runTransaction.mockReset().mockResolvedValue(undefined);
    vi.mocked(logger.warn).mockClear();
  });

  it("warns with the team, note and auth type only when the actor cannot be identified", async () => {
    await fire({...created, authId: "someone-else"});
    expect(logger.warn).toHaveBeenCalledWith("note_audit_actor_unknown", {teamId: "t1", noteId: "n1", authType: "api_key"});
  });

  it("does not warn for an identified user or an Admin SDK write", async () => {
    await fire(created);
    await fire({...created, authType: "service_account", authId: undefined});
    expect(logger.warn).not.toHaveBeenCalled();
  });
});

describe("onNoteWritten retries", () => {
  beforeEach(() => {
    db.collection.mockReset().mockReturnValue({doc: vi.fn(() => docRef)} as never);
    db.runTransaction.mockReset();
  });

  it("treats an entry that already exists for this event as written", async () => {
    db.runTransaction.mockRejectedValue(Object.assign(new Error("exists"), {code: 6}));
    await expect(fire(created)).resolves.toBeUndefined();
  });

  it("rethrows any other failure so the platform retries the event", async () => {
    db.runTransaction.mockRejectedValue(Object.assign(new Error("unavailable"), {code: 14}));
    await expect(fire(created)).rejects.toMatchObject({code: 14});
  });
});
