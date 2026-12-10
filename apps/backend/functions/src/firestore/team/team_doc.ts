import {logger} from "firebase-functions/v2";
import {HttpsError} from "firebase-functions/v2/https";
import {ERROR_CODES} from "../../constants/tn_error_codes";
import {TeamDoc, teamDocSchema} from "../../schemas/team_schemas";

// Parses a stored team document; a malformed one is a server fault, never the caller's.
export function parseTeamDoc(teamId: string, data: unknown): TeamDoc {
  const result = teamDocSchema.safeParse(data);
  if (!result.success) {
    logger.error("team_doc_malformed", {teamId, issueCount: result.error.issues.length});
    throw new HttpsError(ERROR_CODES.FIREBASE_INTERNAL, "Team document is malformed.", {code: ERROR_CODES.TN_TEAM_DATA_INVALID});
  }
  return result.data;
}
