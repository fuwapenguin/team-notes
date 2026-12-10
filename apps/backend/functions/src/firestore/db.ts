import {getFirestore, Firestore} from "firebase-admin/firestore";

/**
 * The Firestore client every callable, trigger and helper uses.
 *
 * @return {Firestore} The client for the project's (default) database.
 */
export function getDb(): Firestore {
  return getFirestore();
}
