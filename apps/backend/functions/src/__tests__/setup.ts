import {vi} from "vitest";

const mockFirestoreDb = {
  collection: vi.fn(),
  collectionGroup: vi.fn(),
  batch: vi.fn(),
  runTransaction: vi.fn(),
  recursiveDelete: vi.fn(),
};

const mockAuth = {
  getUserByEmail: vi.fn(),
  deleteUser: vi.fn(),
};

// A real class, so `instanceof Timestamp` in production code works on values the tests build.
const {MockTimestamp} = vi.hoisted(() => ({
  MockTimestamp: class Timestamp {
    constructor(private readonly millis: number) {}
    static fromDate(date: Date): Timestamp {
      return new Timestamp(date.getTime());
    }
    static fromMillis(millis: number): Timestamp {
      return new Timestamp(millis);
    }
    toDate(): Date {
      return new Date(this.millis);
    }
    toMillis(): number {
      return this.millis;
    }
  },
}));

vi.mock("firebase-admin/app", () => ({initializeApp: vi.fn(), getApps: vi.fn(() => [])}));
vi.mock("firebase-admin/auth", () => ({getAuth: vi.fn(() => mockAuth)}));
vi.mock("firebase-admin/firestore", () => ({
  FieldValue: {serverTimestamp: vi.fn(() => "MOCK_SERVER_TIMESTAMP")},
  Timestamp: MockTimestamp,
  getFirestore: vi.fn(() => mockFirestoreDb),
}));

vi.mock("firebase-functions/v2", () => ({
  logger: {debug: vi.fn(), info: vi.fn(), warn: vi.fn(), error: vi.fn()},
}));

vi.mock("firebase-functions/v2/options", () => ({setGlobalOptions: vi.fn()}));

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
