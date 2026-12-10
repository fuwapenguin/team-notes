import {afterAll, beforeAll, beforeEach, describe, it} from "vitest";
import {RulesTestEnvironment} from "@firebase/rules-unit-testing";
import {deleteDoc, doc, getDoc, serverTimestamp, setDoc, updateDoc} from "firebase/firestore";
import {COLLECTIONS} from "../../constants/firestore_collections";
import {bootRulesTestEnv, expectAllowed, expectDenied, firestoreAs, PAST, seedDocs, unverifiedFirestoreAs} from "./helpers";

describe("firestore.rules: users/{uid}", () => {
  let env: RulesTestEnvironment;
  const as = (uid: string | null) => firestoreAs(env, uid);
  const userDoc = (uid: string | null, id: string) => doc(as(uid), COLLECTIONS.USERS, id);
  const unverifiedUserDoc = (uid: string, id: string, withoutClaim = false) => doc(unverifiedFirestoreAs(env, uid, withoutClaim), COLLECTIONS.USERS, id);
  const profile = (uid: string, overrides: Record<string, unknown> = {}) => ({
    displayName: "Ann",
    email: `${uid}@example.test`,
    createdAt: serverTimestamp(),
    ...overrides,
  });

  beforeAll(async () => {
    env = await bootRulesTestEnv("demo-rules-users");
  });

  beforeEach(async () => {
    await env.clearFirestore();
    await seedDocs(env, {[`${COLLECTIONS.USERS}/alice`]: {displayName: "Alice", email: "alice@example.test", createdAt: PAST}});
  });

  afterAll(async () => {
    await env.cleanup();
  });

  describe("create", () => {
    it("allows a user to create their own valid profile", async () => {
      await expectAllowed(setDoc(userDoc("ann", "ann"), profile("ann")));
    });

    it("denies creating another user's profile", async () => {
      await expectDenied(setDoc(userDoc("ann", "bob"), profile("bob")));
    });

    it("denies an unauthenticated create", async () => {
      await expectDenied(setDoc(userDoc(null, "ann"), profile("ann")));
    });

    it("allows an unverified user to create their own profile, because sign-up writes it before verification", async () => {
      await expectAllowed(setDoc(unverifiedUserDoc("ann", "ann"), profile("ann")));
      await expectAllowed(setDoc(unverifiedUserDoc("cy", "cy", true), profile("cy")));
    });

    it("still applies the field checks to an unverified create", async () => {
      await expectDenied(setDoc(unverifiedUserDoc("ann", "bob"), profile("bob")));
      await expectDenied(setDoc(unverifiedUserDoc("ann", "ann"), profile("ann", {email: "other@example.test"})));
      await expectDenied(setDoc(unverifiedUserDoc("ann", "ann"), profile("ann", {isAdmin: true})));
    });

    it("denies an email that is not the token email", async () => {
      await expectDenied(setDoc(userDoc("ann", "ann"), profile("ann", {email: "other@example.test"})));
    });

    it("denies an empty or too long displayName", async () => {
      await expectDenied(setDoc(userDoc("ann", "ann"), profile("ann", {displayName: ""})));
      await expectDenied(setDoc(userDoc("ann", "ann"), profile("ann", {displayName: "x".repeat(81)})));
    });

    it("allows a displayName of exactly 80 chars", async () => {
      await expectAllowed(setDoc(userDoc("ann", "ann"), profile("ann", {displayName: "x".repeat(80)})));
    });

    it("denies a createdAt that is not request.time", async () => {
      await expectDenied(setDoc(userDoc("ann", "ann"), profile("ann", {createdAt: PAST})));
    });

    it("denies extra or missing fields", async () => {
      await expectDenied(setDoc(userDoc("ann", "ann"), profile("ann", {isAdmin: true})));
      await expectDenied(setDoc(userDoc("ann", "ann"), {displayName: "Ann", email: "ann@example.test"}));
    });
  });

  describe("read", () => {
    it("allows reading your own profile", async () => {
      await expectAllowed(getDoc(userDoc("alice", "alice")));
    });

    it("denies reading another profile", async () => {
      await expectDenied(getDoc(userDoc("bob", "alice")));
    });

    it("denies an unauthenticated read", async () => {
      await expectDenied(getDoc(userDoc(null, "alice")));
    });

    it("still lets an unverified user read their own profile", async () => {
      await expectAllowed(getDoc(unverifiedUserDoc("alice", "alice")));
    });
  });

  describe("update and delete", () => {
    it("allows changing your own displayName", async () => {
      await expectAllowed(updateDoc(userDoc("alice", "alice"), {displayName: "Alice B"}));
    });

    it("denies an update from a caller whose email is not verified", async () => {
      await expectDenied(updateDoc(unverifiedUserDoc("alice", "alice"), {displayName: "Alice B"}));
      await expectDenied(updateDoc(unverifiedUserDoc("alice", "alice", true), {displayName: "Alice B"}));
    });

    it("denies changing createdAt", async () => {
      await expectDenied(updateDoc(userDoc("alice", "alice"), {createdAt: serverTimestamp()}));
    });

    it("denies changing email away from the token email", async () => {
      await expectDenied(updateDoc(userDoc("alice", "alice"), {email: "new@example.test"}));
    });

    it("denies adding fields", async () => {
      await expectDenied(updateDoc(userDoc("alice", "alice"), {role: "admin"}));
    });

    it("denies updating another profile", async () => {
      await expectDenied(updateDoc(userDoc("bob", "alice"), {displayName: "Hacked"}));
    });

    it("denies deleting a profile from the client, even your own", async () => {
      await expectDenied(deleteDoc(userDoc("alice", "alice")));
      await expectDenied(deleteDoc(unverifiedUserDoc("alice", "alice")));
    });
  });
});
