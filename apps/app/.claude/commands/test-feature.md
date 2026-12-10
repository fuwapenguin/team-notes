---
description: Make a feature properly tested — audit gaps with test-coverage-auditor, fill them with the testing agent, prove new tests have teeth, then run the suite. Pass a path or feature name (e.g. /test-feature lib/data/services/foo_service.dart).
---

Drive a feature from "untested" to "covered" using the two test agents in sequence. This command does not write production code.

Scope = the argument (a file, a folder, or a feature name). If none was given, ask which path or feature to cover and stop until they answer.

1. **Establish scope.**
   - Resolve the argument to concrete paths under lib/. If it names a feature, Glob for the matching directory and confirm the file set.
   - `git --no-pager diff --stat main...HEAD -- <path>` to note what is new vs pre-existing on this branch.
   - Check the harness exists: test dependencies are declared and at least one test runs. If the harness is empty, expect the `testing` agent (write-scoped to test dirs) to be blocked on the dependency manifest; tell the user which dev dependencies are needed and add them only with their yes, then hand the work back.

2. **Audit the gaps.** Launch `test-coverage-auditor` (read-only):
   "Audit test coverage for `<scope>`. Re-verify which harnesses exist, map each production file to the layer model (unit / controller / widget / journey / integration / smoke / golden), mark layers without a harness as 'gap — no harness yet', and return missing and partial coverage with file:line evidence plus a prioritised test plan. Do not write anything."

3. **Show the plan.** Summarise the auditor's CRITICAL + HIGH gaps in a few lines. If the feature is already well covered, say so and stop; do not manufacture busywork.

4. **Fill the gaps.** Launch `testing` with the auditor's prioritised plan pasted into the brief:
   "Write the tests in this plan for `<scope>`, only in layers that already have a harness. Follow the project's testing skills and `.claude/rules/` test rules. Cover the happy path AND at least one failure / boundary branch per file. Do NOT modify production code; if something is untestable, report why and stop. Run the new tests, then the full suite. Report what you added and any code smell you could not fix from a test file."
   - Flutter, add to the brief: "Repository scope → prefer `fake_cloud_firestore` (no mock generation). Service / controller scope → Mockito `@GenerateNiceMocks`. Assert localized strings for every locale in en, nl. If a mock entry changes, regenerate with a FULL `dart run build_runner build --delete-conflicting-outputs` (prefix `fvm` where the repo pins Flutter) — NEVER `--build-filter`, it deletes other generated files. Use the journey / golden / integration harness only if it already exists."
   - The `testing` agent is write-scoped to test directories by its guard hook; it cannot touch production code.

5. **Prove the teeth.** For every NEW redirect / guard / status-transition / journey branch, confirm the test fails when the production behaviour is broken: temporarily break the branch, see the test go red, revert, and confirm the revert is clean (`git diff` on the production file is empty). A test that passes against broken code is worse than no test. State in the summary which teeth-checks were done.

6. **Verify green.** Run the affected tests, then `flutter test` for the whole suite, and `dart analyze`. Fix analyzer issues in test files; report analyzer issues in production files rather than fixing them here. If anything is red, report the failure and the likely cause; do not paper over it.

7. **Report:** layers that were missing, tests added (file + count), coverage delta if measured, suite and analyzer result, teeth-checks done, every "gap — no harness yet" (needs a separate decision to stand up the harness), and every untestable spot or production smell the testing agent flagged (a production seam worth a follow-up — surface it, don't fix it here).

Rules:
- Do NOT lower a coverage bar or `skip:` a hard branch to get green. Name how to test it, or report it as a production-code blocker and stop.
