import {afterAll, beforeAll, beforeEach, describe, it} from "vitest";
import {RulesTestEnvironment} from "@firebase/rules-unit-testing";
import {addDoc, collection, deleteDoc, doc, getDoc, getDocs, serverTimestamp, setDoc, updateDoc} from "firebase/firestore";
import {AUDIT_ACTIONS} from "../../constants/audit_catalog";
import {COLLECTIONS} from "../../constants/firestore_collections";
import {bootRulesTestEnv, expectAllowed, expectDenied, firestoreAs, PAST, seedDocs, teamSeed} from "./helpers";

const AUDIT_LOG = `${COLLECTIONS.TEAMS}/t/${COLLECTIONS.TEAM_AUDIT_LOG_SUBCOLLECTION}`;

describe("firestore.rules: teams/{teamId}/auditLog/{entryId}", () => {
  let env: RulesTestEnvironment;
  const as = (uid: string | null) => firestoreAs(env, uid);
  const entry = {action: AUDIT_ACTIONS.NOTE_CREATED, actorId: "owner", targetId: "n1", at: PAST};

  beforeAll(async () => {
    env = await bootRulesTestEnv("demo-rules-audit-log");
  });

  beforeEach(async () => {
    await env.clearFirestore();
    await seedDocs(env, {[`${COLLECTIONS.TEAMS}/t`]: teamSeed(), [`${AUDIT_LOG}/e1`]: entry});
  });

  afterAll(async () => {
    await env.cleanup();
  });

  it("allows the team owner to read and list entries", async () => {
    await expectAllowed(getDoc(doc(as("owner"), AUDIT_LOG, "e1")));
    await expectAllowed(getDocs(collection(as("owner"), AUDIT_LOG)));
  });

  it("denies editors, viewers, outsiders and unauthenticated users", async () => {
    for (const uid of ["editor", "viewer", "outsider", null]) {
      await expectDenied(getDoc(doc(as(uid), AUDIT_LOG, "e1")));
      await expectDenied(getDocs(collection(as(uid), AUDIT_LOG)));
    }
  });

  it("denies every client write, including the owner's", async () => {
    for (const uid of ["owner", "editor", "outsider"]) {
      const db = as(uid);
      await expectDenied(addDoc(collection(db, AUDIT_LOG), {...entry, at: serverTimestamp()}));
      await expectDenied(setDoc(doc(db, AUDIT_LOG, "e2"), entry));
      await expectDenied(updateDoc(doc(db, AUDIT_LOG, "e1"), {actorId: "system"}));
      await expectDenied(deleteDoc(doc(db, AUDIT_LOG, "e1")));
    }
  });
});
