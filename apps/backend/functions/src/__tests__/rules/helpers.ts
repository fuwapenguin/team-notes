import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {expect} from "vitest";
import {initializeTestEnvironment, RulesTestContext, RulesTestEnvironment} from "@firebase/rules-unit-testing";
import {doc, Firestore, setDoc, Timestamp} from "firebase/firestore";

/**
 * Boots the rules harness against the Firestore emulator that `npm run test:rules:emul` started.
 *
 * Every test file passes its own projectId: the emulator outlives a file, so a shared id would share seed data.
 *
 * @param {string} projectId Unique per test file.
 * @return {Promise<RulesTestEnvironment>} The harness.
 */
export async function bootRulesTestEnv(projectId: string): Promise<RulesTestEnvironment> {
  const rulesPath = resolve(__dirname, "../../../../firestore.rules");
  const port = parseInt(process.env.FIRESTORE_EMULATOR_PORT ?? "8080", 10);
  return await initializeTestEnvironment({
    projectId,
    firestore: {rules: readFileSync(rulesPath, "utf8"), host: "127.0.0.1", port},
  });
}

// The harness hands out the compat instance; the modular API accepts it at runtime.
const modular = (context: RulesTestContext): Firestore => context.firestore() as unknown as Firestore;

/** The Firestore client of a signed-in user with a verified email claim, or of a signed-out caller for null. */
export function firestoreAs(env: RulesTestEnvironment, uid: string | null): Firestore {
  if (uid === null) return modular(env.unauthenticatedContext());
  return modular(env.authenticatedContext(uid, {email: `${uid}@example.test`, email_verified: true}));
}

/** The Firestore client of a signed-in user whose email is not verified, with `email_verified: false` or, for withoutClaim, no claim at all. */
export function unverifiedFirestoreAs(env: RulesTestEnvironment, uid: string, withoutClaim = false): Firestore {
  const email = `${uid}@example.test`;
  return modular(env.authenticatedContext(uid, withoutClaim ? {email} : {email, email_verified: false}));
}

export async function seedDocs(env: RulesTestEnvironment, docs: Record<string, Record<string, unknown>>): Promise<void> {
  await env.withSecurityRulesDisabled(async (context) => {
    const db = modular(context);
    for (const [path, data] of Object.entries(docs)) {
      await setDoc(doc(db, path), data);
    }
  });
}

export const PAST = Timestamp.fromMillis(0);

/** A team with an owner, an editor and a viewer. */
export const teamSeed = (name = "T") => ({
  name,
  ownerId: "owner",
  memberIds: ["owner", "editor", "viewer"],
  roles: {owner: "owner", editor: "editor", viewer: "viewer"},
  createdAt: PAST,
});

export async function expectAllowed<T>(p: Promise<T>): Promise<T> {
  return await p;
}

export async function expectDenied(p: Promise<unknown>): Promise<void> {
  await expect(p).rejects.toMatchObject({code: "permission-denied"});
}
