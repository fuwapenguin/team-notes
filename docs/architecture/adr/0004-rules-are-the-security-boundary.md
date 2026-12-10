# 0004: Firestore rules are the security boundary; callables for what rules cannot check
> Status: accepted · Date: 2026-12-10 · Decider: Stefan
> Area: data, security

**In short:** Every permission is enforced on the server. Clients write directly only when the rules can check the whole write; everything else goes through a validated server call.

**Links:** `apps/backend/firestore.rules`, `apps/backend/functions/src/__tests__/`

## Context
Firebase clients talk to Firestore directly and the app can be modified, so a check in the UI protects nothing.

## Decision
- Every client permission is in `firestore.rules` and covered by allow **and** deny tests on the emulator.
- Clients write directly only when the rules can validate fields, sizes, roles and timestamps (notes, team name).
- Lookups, writes to other users' data and multi-document changes (membership, export, account deletion) are callables using the Admin SDK, with zod validation and explicit ownership checks.
- Audit entries are written only by server code (triggers and callables, through the Admin SDK); the rules deny every client write to `auditLog`.

## Consequences
- Note writes stay fast and work offline.
- Callables bypass the rules, so their own tests carry the permission checks.
- Rules do not filter queries: the app must query `memberIds` array-contains the user, or Firestore rejects the query.
