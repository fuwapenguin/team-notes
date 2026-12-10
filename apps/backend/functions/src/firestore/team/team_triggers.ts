import {logger} from "firebase-functions/v2";
import {onDocumentDeleted} from "firebase-functions/v2/firestore";
import {COLLECTIONS} from "../../constants/firestore_collections";
import {getDb} from "../db";

const TEAM_SUBCOLLECTIONS = [COLLECTIONS.TEAM_NOTES_SUBCOLLECTION, COLLECTIONS.TEAM_AUDIT_LOG_SUBCOLLECTION] as const;

// A deleted document keeps its subcollections, so the team's notes and audit log are removed here; a retry resumes the delete.
export const onTeamDeleted = onDocumentDeleted({document: `${COLLECTIONS.TEAMS}/{teamId}`, retry: true, timeoutSeconds: 540}, async (event) => {
  const db = getDb();
  const teamRef = db.collection(COLLECTIONS.TEAMS).doc(event.params.teamId);
  for (const name of TEAM_SUBCOLLECTIONS) {
    await db.recursiveDelete(teamRef.collection(name));
  }
  logger.info("team_subcollections_deleted", {teamId: event.params.teamId});
});
