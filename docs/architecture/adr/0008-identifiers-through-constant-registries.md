# 0008: camelCase names and identifiers only through constant registries
> Status: accepted · Date: 2026-12-10 · Decider: Stefan
> Area: data

**In short:** Collection names, field names, function names and error codes are written once in a registry on each side, in camelCase, and all code uses the registry.

**Links:** app `apps/app/lib/domain/constants/`, backend `apps/backend/functions/src/constants/`

## Decision
- App: `DatabaseConstants`, `BackendFunctions`, `BackendErrors`. Backend: the matching constants modules.
- Typed error codes start with `TN_` and travel in `HttpsError.details.code`; the app maps each to a localized message.
- Stored enum values and fields are camelCase.

## Consequences
- A rename is one change per side, and a typo fails to compile instead of failing at runtime.
