# 0001: Cloud Functions run in europe-west4
> Status: accepted · Date: 2026-12-10 · Decider: Stefan
> Area: platform

**In short:** All server code runs in Google's data centre in the Netherlands, and the app always calls it there.

**Links:** code `apps/backend/functions/src/constants/`, `apps/app/lib/data/firebase/`

## Context
- Personal data (names, emails, note text) is processed by the functions. Keeping processing in the EU keeps the GDPR story simple.
- The region is set once in a backend constant and once in the app's Functions provider; a mismatch makes every callable fail with `not-found`.

## Decision
`europe-west4` for every function, set through one constant on each side. Firestore location `eur3`.

## Consequences
- A function deployed elsewhere is a bug; code review checks the constant is used.
