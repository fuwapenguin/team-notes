# Decision records

One file per decision that still binds the code or the way we work. Format and process: `.claude/agents/solution-architect.md` in either app. Status `proposed` means it waits for the owner to confirm it says what was decided; an agent never accepts a record on its own. These records were drafted while the template was built and accepted together on 2026-12-10, when it was made public, so they share that date.

| # | Decision | Status | Area | In short |
|---|---|---|---|---|
| 0001 | [Cloud Functions run in europe-west4](0001-cloud-functions-region-europe-west4.md) | accepted | platform | All server code runs in Google's data centre in the Netherlands, and the app always calls it there. |
| 0002 | [No always-on instances](0002-no-always-on-instances.md) | accepted | platform | No function keeps a warm copy running; cold starts are fixed in code. |
| 0003 | [One repository for app, backend and docs](0003-monorepo.md) | accepted | platform | App, backend and docs live in one repository, checked by one CI workflow. |
| 0004 | [Firestore rules are the security boundary](0004-rules-are-the-security-boundary.md) | accepted | data, security | Every permission is enforced on the server; clients write directly only when the rules can check the whole write. |
| 0005 | [Emulators and a demo- project id](0005-emulator-only-demo-project.md) | accepted | platform | The template runs entirely on the Firebase emulators, with no credentials. |
| 0006 | [Anonymise shared notes and audit entries on account deletion](0006-anonymise-shared-notes-on-erasure.md) | accepted | data, privacy | Deleting an account removes the person; their notes and audit entries in other teams stay without their uid. |
| 0007 | [Clean Architecture layering](0007-clean-architecture-layering.md) | accepted | app | Four layers, each talking only to the one directly below it. |
| 0008 | [Identifiers through constant registries](0008-identifiers-through-constant-registries.md) | accepted | data | Names and error codes are written once in a registry, in camelCase. |
| 0009 | [Timestamp naming and converters](0009-timestamp-naming-and-converters.md) | accepted | data | Dates are `createdAt` / `updatedAt`, always through one converter. |
| 0010 | [Three Firebase projects; production only with an explicit yes](0010-three-projects-production-only-with-explicit-yes.md) | accepted | platform, security | A real deployment gets development, staging and production, and production changes only after a person says yes. |
| 0011 | [Deploys and releases run in CI from the environment branches](0011-deploys-run-in-ci-from-environment-branches.md) | accepted | platform | Merging tested code into dev, staging or main updates that environment; nobody deploys from a laptop. |
