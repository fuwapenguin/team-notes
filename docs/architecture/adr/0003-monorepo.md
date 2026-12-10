# 0003: One repository for app, backend and docs
> Status: accepted · Date: 2026-12-10 · Decider: Stefan
> Area: platform

**In short:** The Flutter app (`apps/app/`), the backend (`apps/backend/`) and the shared docs (`docs/`) live in one repository, checked by one CI workflow. Each app has its own Claude setup (`.claude/`, `CLAUDE.md`).

## Context
The app, the Firestore rules and the Cloud Functions share one data contract (`docs/architecture/data/data-model.md`). Changing a field touches all three.

## Options
- A: one repository (chosen). A contract change lands in one pull request, reviewed and tested together.
- B: separate app and backend repositories. Fits teams that release them on different schedules; the contract then needs its own versioned home.

## Consequences
- CI runs app and backend jobs in parallel on every PR.
