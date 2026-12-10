import {HttpsError} from "firebase-functions/v2/https";
import {expect} from "vitest";
import {ERROR_CODES} from "../../constants/tn_error_codes";

type TnErrorCode = Extract<(typeof ERROR_CODES)[keyof typeof ERROR_CODES], `TN_${string}`>;

/** Asserts that fn throws an HttpsError with the given status and `details.code`. */
export function expectHttpsError(fn: () => unknown, status: string, code: TnErrorCode): HttpsError {
  try {
    fn();
  } catch (error: unknown) {
    expect(error).toBeInstanceOf(HttpsError);
    const httpsError = error as HttpsError;
    expect(httpsError.code).toBe(status);
    expect(httpsError.details).toMatchObject({code});
    return httpsError;
  }
  return expect.fail(`Expected HttpsError ${status} / ${code}`);
}
