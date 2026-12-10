import {Timestamp} from "firebase-admin/firestore";

export type Json = string | number | boolean | null | Json[] | {[key: string]: Json};

// Turns stored Firestore data into plain JSON: timestamps become ISO strings, anything else unrepresentable null.
export function toJson(value: unknown): Json {
  if (value instanceof Timestamp) return value.toDate().toISOString();
  if (value instanceof Date) return value.toISOString();
  if (Array.isArray(value)) return value.map(toJson);
  if (value !== null && typeof value === "object") return Object.fromEntries(Object.entries(value).map(([key, inner]) => [key, toJson(inner)]));
  if (typeof value === "string" || typeof value === "number" || typeof value === "boolean") return value;
  return null;
}
