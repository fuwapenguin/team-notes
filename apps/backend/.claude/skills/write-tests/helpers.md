# Test helper templates (Vitest, Cloud Functions)

Starting points for a backend without test infrastructure. Adapt names and paths to the repo;
if helpers already exist, use them instead.

## vitest.config.ts (offline default run)
```ts
import {defineConfig} from "vitest/config";

export default defineConfig({
  test: {
    globals: true,
    environment: "node",
    include: ["src/__tests__/**/*.test.ts"],
    exclude: ["src/__tests__/**/*.online.test.ts", "node_modules/**", "lib/**"],
    setupFiles: ["src/__tests__/setup.ts"],
    testTimeout: 10000,
  },
});
```
Online runs use a second config (`vitest.online.config.ts`) whose `include` is
`src/__tests__/online/**/*.online.test.ts` and whose `setupFiles` is the online setup.
Add both config files to the ESLint `ignorePatterns` (see `styling-and-linting`).

`package.json` scripts:
```json
{
  "test": "vitest run",
  "test:watch": "vitest",
  "test:online": "vitest run --config vitest.online.config.ts"
}
```

## setup.ts (offline): onCall returns the raw handler
```ts
import {vi} from "vitest";

vi.mock("firebase-functions/https", async (orig) => {
  const actual = await orig<typeof import("firebase-functions/https")>();
  return {
    ...actual,
    onCall: (optsOrHandler: unknown, maybeHandler?: unknown) =>
      typeof optsOrHandler === "function" ? optsOrHandler : maybeHandler,
  };
});

vi.mock("firebase-functions/params", () => ({
  defineSecret: (name: string) => ({name, value: () => `test-${name}`}),
  defineString: (name: string) => ({name, value: () => `test-${name}`}),
}));
```
Mock the import path the source actually uses (`firebase-functions/https` or
`firebase-functions/v2/https`); a mismatch silently leaves the real `onCall` in place.

## auth.mock.ts
```ts
import type {CallableRequest} from "firebase-functions/https";

export function authenticatedRequest<T>(uid: string, data: T, token: Record<string, unknown> = {}): CallableRequest<T> {
  return {
    data,
    auth: {uid, token: {email_verified: true, ...token}},
    rawRequest: {} as never,
  } as unknown as CallableRequest<T>;
}

export function unauthenticatedRequest<T>(data: T): CallableRequest<T> {
  return {data, auth: undefined, rawRequest: {} as never} as unknown as CallableRequest<T>;
}
```
Use fictional ids and `example.com` emails only.

## firestore.mock.ts (minimal shape)
```ts
import {vi} from "vitest";

export function createMockDocSnapshot(id: string, fields?: Record<string, unknown>) {
  return {
    id,
    exists: fields !== undefined,
    data: () => fields,
    get: (f: string) => fields?.[f],
    ref: {id, path: `mock/${id}`},
  };
}

export function createMockQuerySnapshot(docs: Array<ReturnType<typeof createMockDocSnapshot>> = []) {
  return {empty: docs.length === 0, size: docs.length, docs};
}

export function setupFirestoreMock(getFirestoreMock: ReturnType<typeof vi.fn>) {
  const docApi = {
    get: vi.fn().mockResolvedValue(createMockDocSnapshot("mock-id")),
    set: vi.fn().mockResolvedValue(undefined),
    update: vi.fn().mockResolvedValue(undefined),
    delete: vi.fn().mockResolvedValue(undefined),
  };
  const query = {
    where: vi.fn().mockReturnThis(),
    orderBy: vi.fn().mockReturnThis(),
    limit: vi.fn().mockReturnThis(),
    get: vi.fn().mockResolvedValue(createMockQuerySnapshot()),
    doc: vi.fn().mockReturnValue(docApi),
  };
  const batch = {set: vi.fn(), update: vi.fn(), delete: vi.fn(), commit: vi.fn().mockResolvedValue(undefined)};
  getFirestoreMock.mockReturnValue({
    collection: vi.fn().mockReturnValue(query),
    doc: vi.fn().mockReturnValue(docApi),
    batch: vi.fn().mockReturnValue(batch),
    runTransaction: vi.fn(async (fn: (tx: unknown) => unknown) => fn({get: docApi.get, set: vi.fn(), update: vi.fn()})),
  });
  return {query, docApi, batch};
}
```
Fakes do not prove query semantics (orderBy, `!=`, ranges, indexes) or rules: cover those online.

## fetch.mock.ts
```ts
import {vi} from "vitest";

export function mockFetchSuccess(body: unknown, status = 200) {
  vi.spyOn(globalThis, "fetch").mockResolvedValueOnce(
    new Response(JSON.stringify(body), {status, headers: {"Content-Type": "application/json"}}),
  );
}

export function mockFetchError(status = 500, body: unknown = {error: "mock"}) {
  mockFetchSuccess(body, status);
}

export function mockFetchSequence(responses: Array<{body: unknown; status?: number}>) {
  const spy = vi.spyOn(globalThis, "fetch");
  for (const r of responses) {
    spy.mockResolvedValueOnce(new Response(JSON.stringify(r.body), {status: r.status ?? 200}));
  }
}
```
Assert the request shape too (URL, method, headers present, body), not only the response path.

## online/helpers/emulator.helper.ts
```ts
import {getFirestore, Timestamp} from "firebase-admin/firestore";

const PROJECT = process.env.GCLOUD_PROJECT!;
const HOST = process.env.FIRESTORE_EMULATOR_HOST!;

export async function clearFirestore(): Promise<void> {
  const res = await fetch(
    `http://${HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`,
    {method: "DELETE"},
  );
  if (!res.ok) throw new Error(`clearFirestore failed: ${res.status}`);
}

export async function seedUser(uid: string, data: Record<string, unknown> = {}) {
  await getFirestore().doc(`users/${uid}`).set({
    firstName: "Test", email: `${uid}@example.com`,
    dateCreated: Timestamp.now(), ...data,
  });
}

export const getDoc = (collection: string, id: string) => getFirestore().collection(collection).doc(id).get();
```
Seed helpers use `COLLECTIONS` in real code; literal paths above are for brevity.
