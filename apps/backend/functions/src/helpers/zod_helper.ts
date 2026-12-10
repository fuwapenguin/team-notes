import {z} from "zod";
import {logger} from "firebase-functions/v2";
import {HttpsError} from "firebase-functions/v2/https";
import {ERROR_CODES} from "../constants/tn_error_codes";

const NO_SLASH = /^[^/]+$/;

// A Firestore document id handed in by a client: one path segment, never `.` or `..`.
export const documentId = (): z.ZodType<string, string> =>
  z
    .string()
    .min(1)
    .max(1500)
    .regex(NO_SLASH)
    .refine((id) => id !== "." && id !== "..");

export const authUid = (): z.ZodType<string, string> => z.string().min(1).max(128).regex(NO_SLASH);

// A client-generated key that makes a retried call return the first call's result.
export const operationId = (): z.ZodType<string, string> =>
  z
    .string()
    .min(8)
    .max(128)
    .regex(/^[A-Za-z0-9_-]+$/);

export const emailAddress = (): z.ZodType<string, string> => z.string().trim().toLowerCase().pipe(z.email().max(254));

type ReportedIssue = {code: string; path: Array<string | number>};

// Paths and codes only: a rejected value can be personal data.
const reportedIssues = (issues: readonly z.core.$ZodIssue[]): ReportedIssue[] =>
  issues.map((issue) => ({code: issue.code, path: issue.path.map((segment) => (typeof segment === "number" ? segment : String(segment)))}));

export const validateData = <T>(schema: z.ZodType<T>, data: unknown): T => {
  const result = schema.safeParse(data);
  if (!result.success) {
    const issues = reportedIssues(result.error.issues);
    logger.warn("Zod validation failed", {issueCount: issues.length, issues});
    throw new HttpsError(ERROR_CODES.FIREBASE_INVALID_ARGUMENT, "Validation failed", {code: ERROR_CODES.TN_VALIDATION_ERROR, issues});
  }
  return result.data;
};
