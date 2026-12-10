import {randomUUID} from "node:crypto";
import {getAuth} from "firebase-admin/auth";
import {DocumentData, getFirestore, Timestamp} from "firebase-admin/firestore";
import {COLLECTIONS} from "../../../constants/firestore_collections";

// Admin is initialized in setup.ts.
export const db = getFirestore();
export const auth = getAuth();

const projectId = (): string => process.env.GCLOUD_PROJECT ?? "demo-team-notes";

export async function clearFirestore(): Promise<void> {
  const host = process.env.FIRESTORE_EMULATOR_HOST ?? "127.0.0.1:8080";
  await fetch(`http://${host}/emulator/v1/projects/${projectId()}/databases/(default)/documents`, {method: "DELETE"});
}

export async function clearAuth(): Promise<void> {
  const host = process.env.FIREBASE_AUTH_EMULATOR_HOST ?? "127.0.0.1:9099";
  await fetch(`http://${host}/emulator/v1/projects/${projectId()}/accounts`, {method: "DELETE"});
}

export function uniqueId(prefix: string): string {
  return `${prefix}-${randomUUID().slice(0, 8)}`;
}

export interface TestUser {
  uid: string;
  email: string;
}

export async function createUser(name: string, emailVerified = true): Promise<TestUser> {
  const email = `${uniqueId(name)}@example.test`;
  const user = await auth.createUser({email, emailVerified});
  return {uid: user.uid, email};
}

type CallableRequestStub = {data: unknown; auth?: {uid: string; token: Record<string, unknown>; rawToken: string}};

/** Calls a callable's raw handler (setup.ts unwraps onCall) as the given user, or signed out. */
export function callAs<T = unknown>(callable: unknown, data: unknown, user?: TestUser): Promise<T> {
  const handler = callable as (request: CallableRequestStub) => Promise<T>;
  return handler({data, auth: user === undefined ? undefined : {uid: user.uid, token: {email: user.email}, rawToken: "test"}});
}

type SnapshotStub = {exists: boolean; data: () => DocumentData | undefined};
const snapshot = (data: DocumentData | undefined): SnapshotStub => ({exists: data !== undefined, data: () => data});

export interface AuthContextStub {
  id?: string;
  authType?: string;
  authId?: string;
}

/** Runs a document-written trigger's raw handler as Firestore would after a write; by default an Admin SDK write with a fresh event id. */
export async function fireWritten(
  trigger: unknown,
  params: Record<string, string>,
  before?: DocumentData,
  after?: DocumentData,
  context: AuthContextStub = {},
): Promise<void> {
  const handler = trigger as (event: {
    id: string;
    authType: string;
    authId?: string;
    params: Record<string, string>;
    data: {before: SnapshotStub; after: SnapshotStub};
  }) => Promise<void>;
  await handler({
    id: context.id ?? randomUUID(),
    authType: context.authType ?? "service_account",
    authId: context.authId,
    params,
    data: {before: snapshot(before), after: snapshot(after)},
  });
}

/** Runs a document-deleted trigger's raw handler. */
export async function fireDeleted(trigger: unknown, params: Record<string, string>): Promise<void> {
  const handler = trigger as (event: {params: Record<string, string>}) => Promise<void>;
  await handler({params});
}

export const teamPath = (teamId: string): string => `${COLLECTIONS.TEAMS}/${teamId}`;
export const notesPath = (teamId: string): string => `${teamPath(teamId)}/${COLLECTIONS.TEAM_NOTES_SUBCOLLECTION}`;
export const auditLogPath = (teamId: string): string => `${teamPath(teamId)}/${COLLECTIONS.TEAM_AUDIT_LOG_SUBCOLLECTION}`;

export async function seedProfile(user: TestUser): Promise<void> {
  await db.doc(`${COLLECTIONS.USERS}/${user.uid}`).set({displayName: `Name ${user.uid}`, email: user.email, createdAt: Timestamp.now()});
}

/** A sign-in with a users/{uid} profile, as addMember requires of the user it adds. */
export async function createProfiledUser(name: string, emailVerified = true): Promise<TestUser> {
  const user = await createUser(name, emailVerified);
  await seedProfile(user);
  return user;
}

export async function seedTeam(teamId: string, ownerId: string, members: Record<string, "editor" | "viewer"> = {}): Promise<void> {
  await db.doc(teamPath(teamId)).set({
    name: `Team ${teamId}`,
    ownerId,
    memberIds: [ownerId, ...Object.keys(members)],
    roles: {[ownerId]: "owner", ...members},
    createdAt: Timestamp.now(),
  });
}

export const noteData = (noteId: string, authorId: string, updatedBy = authorId): DocumentData => ({
  title: `Private title ${noteId}`,
  body: `Private body ${noteId}`,
  authorId,
  updatedBy,
  createdAt: Timestamp.now(),
  updatedAt: Timestamp.now(),
});

export async function seedNote(teamId: string, noteId: string, authorId: string, updatedBy = authorId): Promise<void> {
  await db.doc(`${notesPath(teamId)}/${noteId}`).set(noteData(noteId, authorId, updatedBy));
}

export async function auditEntries(teamId: string): Promise<DocumentData[]> {
  const snap = await db.collection(auditLogPath(teamId)).get();
  return snap.docs.map((doc) => doc.data());
}
