import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {ERROR_CODES} from "../constants/tn_error_codes";

export function requireAuth(request: Pick<CallableRequest, "auth">): string {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError(ERROR_CODES.FIREBASE_UNAUTHENTICATED, "Sign-in required.", {code: ERROR_CODES.TN_UNAUTHENTICATED});
  }
  return uid;
}

// The `code` of a firebase-admin Auth error, the only part of it that is safe to log.
export function authErrorCode(error: unknown): string {
  const code = (error as {code?: unknown} | null)?.code;
  return typeof code === "string" ? code : "unknown";
}
