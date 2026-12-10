# 0005: Emulators and a demo- project id, no real Firebase project
> Status: accepted · Date: 2026-12-10 · Decider: Stefan
> Area: platform

**In short:** The template runs entirely on the Firebase Emulator Suite with project id `demo-team-notes`, so anyone can clone and test it at no cost and without credentials.

## Decision
The `demo-` prefix makes the emulators refuse to reach real Google Cloud resources. The app ships emulator-only Firebase options with dummy values; a real deployment generates its own with `flutterfire configure`.

## Consequences
- No secrets or API keys exist in the repo or in CI.
- App Check, real email delivery, working deploy workflows (only switched-off examples, ADR 0011) and production quotas are not shown; `docs/development/production-checklist.md` lists them as steps for a real deployment.
