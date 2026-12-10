---
description: Build a feature end to end — feature-planner plan (or an existing one), main session builds phase by phase, testing adds tests, code-reviewer + bug-hunter review. Stops and asks for /privacy-review when files matching the sensitive paths changed. Use to implement a planned feature.
argument-hint: "<feature, PRD path or plan path>"
disable-model-invocation: true
---

Build `$ARGUMENTS` from plan to reviewed code. The main session writes the product code; agents plan, test and review. This workflow never invokes another command; when one is needed it stops and tells the user.

If `$ARGUMENTS` is empty, ask what to build and stop until the user answers.

## 1. Plan

- Look for an existing plan or tracker for this feature (planning folder, `../../docs/product/prd/`). If one exists, read it and confirm with the user which phase to build.
- No plan yet: spawn `feature-planner` — brief: "Write a phased plan + tracker for <feature> (PRD: <path or none>). Verify the current state in code. Per-phase Definition of Done. Mark phases that touch `lib/data/repositories/firebase_functions/**`. Hand unresolved decisions back."
- Show the phases and open decisions. **Stop until the user approves the plan.**
- If the plan touches files matching `lib/data/repositories/firebase_functions/**`, say now that a privacy review will be needed before this can be called done.

## 2. Build (main session), one phase at a time

- Read the rules and skills that apply to the files you touch (`.claude/rules/`, the skills named in the plan).
- Implement the phase. Follow `CLAUDE.md`; reuse existing helpers and widgets; no shortcuts.
- Run `dart analyze` and `flutter test`; fix until clean.
- Flutter: run `dart run build_runner build` after Freezed / Riverpod codegen changes and `flutter gen-l10n` after ARB changes, with every locale in en, nl filled.
- Tick the phase checkboxes in the tracker only when its Definition of Done is met.

## 3. Tests

Spawn `testing` — brief: "Add tests for <phase / files>: unit, widget or handler tests for new logic, a regression test for every bug fixed on the way, and rules tests if security rules changed. Cover each acceptance criterion in <plan path>. Do not change production code; if something is hard to test, report why."

Run `flutter test` yourself afterwards. Red → fix the code (main session), not the tests, unless the test is wrong; say which.

## 4. Review

Spawn in parallel, in one message:
- `code-reviewer` — "Review the changes for <feature> (`git diff main...HEAD` plus uncommitted). Convention drift against `CLAUDE.md` and `.claude/rules/`, layering, naming, constants, localization parity (en, nl), reuse. file:line evidence. Under 800 words."
- `bug-hunter` — "Review the same changes for latent bugs: async gaps, races, null traps, leaks, idempotency, time zones, platform divergence, and multi-tenant team data (membership and roles enforced in Firestore rules); personal data in notes; GDPR export and erasure; audit log integrity and data minimisation. Reproduction sketch per finding. Under 1200 words."

Fix the Important findings (main session), re-run analyze and tests, and re-run the reviewer that raised them. At most three cycles; then stop and report what is still open.

If the change touches auth, security rules, secrets, payments or callable auth checks, tell the user that `/audit-change` adds the `security` agent and should be run before merging.

## 5. Sensitive-path check

List the changed files: `git --no-pager diff --name-only main...HEAD` plus `git --no-pager diff --name-only` and `git --no-pager diff --name-only --cached`. Match them against `lib/data/repositories/firebase_functions/**`.

If any file matches and no record in `../../docs/compliance/privacy-reviews/` covers this change: **stop**. Tell the user: "Files that handle sensitive data changed (<list>). Run `/privacy-review <feature>` before this feature is done or released." Do not draft the review yourself.

## 6. Wrap up

- Report: phases built, files changed (stat), test result, review findings fixed and still open, sensitive-path result.
- Do not commit, push or open a pull request without the user's yes. When they say yes, stage files by name.
