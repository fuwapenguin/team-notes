import {afterAll, beforeAll, beforeEach, describe, it} from "vitest";
import {RulesTestEnvironment} from "@firebase/rules-unit-testing";
import {collection, deleteDoc, doc, getDoc, getDocs, setDoc} from "firebase/firestore";
import {COLLECTIONS} from "../../constants/firestore_collections";
import {bootRulesTestEnv, expectDenied, firestoreAs, PAST, seedDocs, teamSeed} from "./helpers";

describe("firestore.rules: sealed collections and default deny", () => {
  let env: RulesTestEnvironment;
  const as = (uid: string | null) => firestoreAs(env, uid);

  beforeAll(async () => {
    env = await bootRulesTestEnv("demo-rules-sealed");
  });

  beforeEach(async () => {
    await env.clearFirestore();
    await seedDocs(env, {
      [`${COLLECTIONS.TEAMS}/t`]: teamSeed(),
      [`${COLLECTIONS.IDEMPOTENCY_KEYS}/k1`]: {uid: "owner", fingerprint: "f", result: {removed: "editor"}, createdAt: PAST, expiresAt: PAST},
    });
  });

  afterAll(async () => {
    await env.cleanup();
  });

  it("denies every client access to idempotency keys, including the caller they belong to", async () => {
    for (const uid of ["owner", "outsider", null]) {
      await expectDenied(getDoc(doc(as(uid), COLLECTIONS.IDEMPOTENCY_KEYS, "k1")));
      await expectDenied(getDocs(collection(as(uid), COLLECTIONS.IDEMPOTENCY_KEYS)));
      await expectDenied(setDoc(doc(as(uid), COLLECTIONS.IDEMPOTENCY_KEYS, "k2"), {uid: "owner"}));
      await expectDenied(deleteDoc(doc(as(uid), COLLECTIONS.IDEMPOTENCY_KEYS, "k1")));
    }
  });

  it("denies collections outside the contract", async () => {
    const db = as("owner");
    await expectDenied(getDoc(doc(db, "admin/config")));
    await expectDenied(setDoc(doc(db, "admin/config"), {open: true}));
    await expectDenied(setDoc(doc(db, `${COLLECTIONS.TEAMS}/t/secrets/s1`), {value: 1}));
  });
});
