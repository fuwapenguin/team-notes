import {afterAll, beforeAll, beforeEach, describe, it} from "vitest";
import {RulesTestEnvironment} from "@firebase/rules-unit-testing";
import {collection, deleteDoc, doc, getDoc, getDocs, serverTimestamp, setDoc, updateDoc} from "firebase/firestore";
import {COLLECTIONS} from "../../constants/firestore_collections";
import {bootRulesTestEnv, expectAllowed, expectDenied, firestoreAs, PAST, seedDocs, teamSeed, unverifiedFirestoreAs} from "./helpers";

const NOTES = `${COLLECTIONS.TEAMS}/t/${COLLECTIONS.TEAM_NOTES_SUBCOLLECTION}`;

describe("firestore.rules: teams/{teamId}/notes/{noteId}", () => {
  let env: RulesTestEnvironment;
  const as = (uid: string | null) => firestoreAs(env, uid);
  const noteDoc = (uid: string | null, id: string) => doc(as(uid), NOTES, id);
  const unverifiedNoteDoc = (uid: string, id: string, withoutClaim = false) => doc(unverifiedFirestoreAs(env, uid, withoutClaim), NOTES, id);
  const newNote = (uid: string, overrides: Record<string, unknown> = {}) => ({
    title: "Title",
    body: "Body",
    authorId: uid,
    updatedBy: uid,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  });
  const edit = (uid: string, overrides: Record<string, unknown> = {}) => ({title: "Edited", updatedBy: uid, updatedAt: serverTimestamp(), ...overrides});
  const stored = (authorId: string) => ({title: "Stored", body: "Stored body", authorId, updatedBy: authorId, createdAt: PAST, updatedAt: PAST});

  beforeAll(async () => {
    env = await bootRulesTestEnv("demo-rules-notes");
  });

  beforeEach(async () => {
    await env.clearFirestore();
    await seedDocs(env, {
      [`${COLLECTIONS.TEAMS}/t`]: teamSeed(),
      [`${NOTES}/byEditor`]: stored("editor"),
      [`${NOTES}/byOwner`]: stored("owner"),
      [`${NOTES}/byViewer`]: stored("viewer"),
    });
  });

  afterAll(async () => {
    await env.cleanup();
  });

  describe("read", () => {
    it("allows every member to read and list notes", async () => {
      for (const uid of ["owner", "editor", "viewer"]) {
        await expectAllowed(getDoc(noteDoc(uid, "byOwner")));
        await expectAllowed(getDocs(collection(as(uid), NOTES)));
      }
    });

    it("still lets a member whose email is not verified read", async () => {
      await expectAllowed(getDoc(unverifiedNoteDoc("viewer", "byOwner")));
    });

    it("denies an outsider and an unauthenticated read", async () => {
      await expectDenied(getDoc(noteDoc("outsider", "byOwner")));
      await expectDenied(getDocs(collection(as("outsider"), NOTES)));
      await expectDenied(getDoc(noteDoc(null, "byOwner")));
    });
  });

  describe("create", () => {
    it("allows the owner and an editor to create", async () => {
      await expectAllowed(setDoc(noteDoc("owner", "n1"), newNote("owner")));
      await expectAllowed(setDoc(noteDoc("editor", "n2"), newNote("editor")));
    });

    it("denies a viewer, an outsider and an unauthenticated create", async () => {
      await expectDenied(setDoc(noteDoc("viewer", "n1"), newNote("viewer")));
      await expectDenied(setDoc(noteDoc("outsider", "n1"), newNote("outsider")));
      await expectDenied(setDoc(noteDoc(null, "n1"), newNote("anon")));
    });

    it("denies an owner or editor whose email is not verified, or whose token has no email_verified claim", async () => {
      await expectDenied(setDoc(unverifiedNoteDoc("owner", "n1"), newNote("owner")));
      await expectDenied(setDoc(unverifiedNoteDoc("editor", "n1"), newNote("editor")));
      await expectDenied(setDoc(unverifiedNoteDoc("editor", "n1", true), newNote("editor")));
    });

    it("denies an authorId or updatedBy that is not the caller", async () => {
      await expectDenied(setDoc(noteDoc("editor", "n1"), newNote("editor", {authorId: "owner"})));
      await expectDenied(setDoc(noteDoc("editor", "n1"), newNote("editor", {updatedBy: "owner"})));
    });

    it("denies timestamps that are not request.time", async () => {
      await expectDenied(setDoc(noteDoc("editor", "n1"), newNote("editor", {createdAt: PAST})));
      await expectDenied(setDoc(noteDoc("editor", "n1"), newNote("editor", {updatedAt: PAST})));
    });

    it("denies extra and missing fields", async () => {
      await expectDenied(setDoc(noteDoc("editor", "n1"), newNote("editor", {pinned: true})));
      const withoutBody: Record<string, unknown> = newNote("editor");
      delete withoutBody.body;
      await expectDenied(setDoc(noteDoc("editor", "n1"), withoutBody));
    });

    it("enforces title length 1..200 and type", async () => {
      await expectDenied(setDoc(noteDoc("editor", "n1"), newNote("editor", {title: ""})));
      await expectDenied(setDoc(noteDoc("editor", "n1"), newNote("editor", {title: "x".repeat(201)})));
      await expectDenied(setDoc(noteDoc("editor", "n1"), newNote("editor", {title: 42})));
      await expectAllowed(setDoc(noteDoc("editor", "n1"), newNote("editor", {title: "x".repeat(200)})));
    });

    it("enforces body length 0..10000", async () => {
      await expectAllowed(setDoc(noteDoc("editor", "n1"), newNote("editor", {body: ""})));
      await expectAllowed(setDoc(noteDoc("editor", "n2"), newNote("editor", {body: "x".repeat(10_000)})));
      await expectDenied(setDoc(noteDoc("editor", "n3"), newNote("editor", {body: "x".repeat(10_001)})));
    });
  });

  describe("update", () => {
    it("allows the owner and an editor to update any note", async () => {
      await expectAllowed(updateDoc(noteDoc("editor", "byOwner"), edit("editor")));
      await expectAllowed(updateDoc(noteDoc("owner", "byEditor"), edit("owner")));
    });

    it("denies an owner or editor whose email is not verified", async () => {
      await expectDenied(updateDoc(unverifiedNoteDoc("owner", "byEditor"), edit("owner")));
      await expectDenied(updateDoc(unverifiedNoteDoc("editor", "byEditor"), edit("editor")));
      await expectDenied(updateDoc(unverifiedNoteDoc("editor", "byEditor", true), edit("editor")));
    });

    it("denies a viewer update, even on their own old note", async () => {
      await expectDenied(updateDoc(noteDoc("viewer", "byViewer"), edit("viewer")));
    });

    it("denies an outsider update", async () => {
      await expectDenied(updateDoc(noteDoc("outsider", "byOwner"), edit("outsider")));
    });

    it("keeps authorId and createdAt immutable", async () => {
      await expectDenied(updateDoc(noteDoc("editor", "byEditor"), edit("editor", {authorId: "owner"})));
      await expectDenied(updateDoc(noteDoc("editor", "byEditor"), edit("editor", {createdAt: serverTimestamp()})));
    });

    it("requires updatedBy == caller and updatedAt == request.time", async () => {
      await expectDenied(updateDoc(noteDoc("editor", "byOwner"), {title: "Edited"}));
      await expectDenied(updateDoc(noteDoc("editor", "byOwner"), edit("editor", {updatedBy: "owner"})));
      await expectDenied(updateDoc(noteDoc("editor", "byOwner"), edit("editor", {updatedAt: PAST})));
    });

    it("denies extra fields and invalid lengths", async () => {
      await expectDenied(updateDoc(noteDoc("editor", "byEditor"), edit("editor", {pinned: true})));
      await expectDenied(updateDoc(noteDoc("editor", "byEditor"), edit("editor", {title: ""})));
      await expectDenied(updateDoc(noteDoc("editor", "byEditor"), edit("editor", {body: "x".repeat(10_001)})));
    });
  });

  describe("delete", () => {
    it("allows the owner to delete any note", async () => {
      await expectAllowed(deleteDoc(noteDoc("owner", "byEditor")));
    });

    it("allows an editor to delete their own note", async () => {
      await expectAllowed(deleteDoc(noteDoc("editor", "byEditor")));
    });

    it("denies the owner and the author when their email is not verified", async () => {
      await expectDenied(deleteDoc(unverifiedNoteDoc("owner", "byEditor")));
      await expectDenied(deleteDoc(unverifiedNoteDoc("editor", "byEditor")));
      await expectDenied(deleteDoc(unverifiedNoteDoc("editor", "byEditor", true)));
    });

    it("denies an editor deleting someone else's note", async () => {
      await expectDenied(deleteDoc(noteDoc("editor", "byOwner")));
    });

    it("denies an author who is now only a viewer", async () => {
      await expectDenied(deleteDoc(noteDoc("viewer", "byViewer")));
    });

    it("denies an outsider and an unauthenticated delete", async () => {
      await expectDenied(deleteDoc(noteDoc("outsider", "byOwner")));
      await expectDenied(deleteDoc(noteDoc(null, "byOwner")));
    });
  });
});
