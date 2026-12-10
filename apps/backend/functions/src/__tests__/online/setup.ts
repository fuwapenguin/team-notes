import {vi} from "vitest";
import {getApps, initializeApp} from "firebase-admin/app";

process.env.FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080";
process.env.FIREBASE_AUTH_EMULATOR_HOST = "127.0.0.1:9099";
process.env.GCLOUD_PROJECT = "demo-team-notes";

// index.ts initializes the app in production; the tests import the functions directly.
if (!getApps().length) {
  initializeApp({projectId: "demo-team-notes"});
}

const {MockHttpsError} = vi.hoisted(() => ({
  MockHttpsError: class HttpsError extends Error {
    code: string;
    details?: unknown;
    constructor(code: string, message: string, details?: unknown) {
      super(message);
      this.code = code;
      this.details = details;
      this.name = "HttpsError";
    }
  },
}));

// The wrappers return the raw handler, which the tests call with a request or an event they build.
vi.mock("firebase-functions/v2/https", () => ({
  onCall: vi.fn((optionsOrHandler: unknown, maybeHandler?: unknown) => maybeHandler || optionsOrHandler),
  HttpsError: MockHttpsError,
}));

vi.mock("firebase-functions/v2/scheduler", () => ({
  onSchedule: vi.fn((options: unknown, handler?: unknown) => handler || options),
}));

vi.mock("firebase-functions/v2/firestore", () => ({
  onDocumentDeleted: vi.fn((options: unknown, handler?: unknown) => handler || options),
  onDocumentWrittenWithAuthContext: vi.fn((options: unknown, handler?: unknown) => handler || options),
}));

vi.mock("firebase-functions/v2", () => ({
  logger: {debug: vi.fn(), info: vi.fn(), warn: vi.fn(), error: vi.fn()},
}));
