---
description: Full launch-readiness sweep — hard mechanical gate, then security, compliance, bug-hunter and test-coverage-auditor in parallel, then launch-gate. Use before cutting a release candidate or promoting dev → staging → prod. Expensive.
---

Run a full launch-readiness sweep. Expensive (five agents). Reserve it for release-candidate cuts, environment promotions and the periodic pre-launch review, not routine PR review. This is a gate, not a deploy. Read-only.

1. **Establish the baseline.**
   - Read `../../docs/development/production-checklist.md` in full. If it does not exist, note that and continue (`launch-gate` will recommend creating it).
   - Identify what is shipping (subproject(s), version string) and the target environment: demo-team-notes → none.
   - Note the current branch, SHA, latest tag and any uncommitted changes.
   - Change window: `git --no-pager log --oneline <last-tag>..HEAD` and `git --no-pager diff <last-tag>..HEAD --stat` (fall back to `git log --since="7 days ago" --oneline` when there is no tag).
   - Check for dependency updates in the window (lockfiles, manifests).
   - If the project tracks issues in an MCP-reachable tracker, list open CRITICAL / HIGH issues; agents do not see the tracker.

2. **Hard mechanical gate.** Run `cd functions && npm run typecheck` and `cd functions && npm test`. Both must be clean. If either is red, stop: report NOT READY with the failing output and do not spawn the agents.

3. **First wave — four parallel audits**, in a single message:
   - `security` — scope: "Full security audit of functions/src/ plus security rules at release candidate. Walk your full checklist: rules, auth, App Check, input validation on every callable / handler, secrets, upload rollback, tenant scoping, OWASP (API / Mobile) Top 10, rate limits and cost abuse, CORS, personal-data logging, dependency CVEs (verify advisories via WebFetch), infrastructure / RBAC, and multi-tenant team data (membership and roles enforced in Firestore rules); personal data in notes; GDPR export and erasure; audit log integrity and data minimisation. Report CRITICAL / HIGH findings that would block a release. Under 1500 words."
   - `compliance` — scope: "Full compliance sweep for the personal data Team Notes actually processes: GDPR / AVG / UAVG (extra weight on minors per Art. 8 if they are users), Telecommunicatiewet art. 11.7a, NIS2, DSA, EU AI Act transparency for AI features, third-country transfers to AI or cloud providers, data residency (EU regions), retention, right-to-erasure cascade, audit trail, Google Play and App Store policies where apps ship, ISO 27001/27002 where claimed. Verify against current primary sources via WebSearch. Flag any gate that blocks the promotion and anything (health data, payments) that needs separate review. Under 1200 words."
   - `bug-hunter` — scope: "Full bug sweep across all modules at release candidate. Walk every category, with weight on classes that only show in long-running or high-volume use: resource and goroutine / subscription leaks, races, missing awaits, transaction misuse, idempotency, clock drift, platform divergence, deep-link flows, and multi-tenant team data (membership and roles enforced in Firestore rules); personal data in notes; GDPR export and erasure; audit log integrity and data minimisation. Report CRITICAL + HIGH. Under 1200 words."
   - `test-coverage-auditor` — scope: "Report coverage gaps that are risky for this release: untested auth paths, untested tenant-isolation, untested security-sensitive filters, untested payment / state-transition logic. Read-only. Under 800 words."

4. **Second wave — launch-gate.** When all four complete:
   - `launch-gate` — scope: "Full sweep of `../../docs/development/production-checklist.md` (if it exists). Read the latest security / compliance / bug-hunter / test-coverage-auditor memory in `.claude/agent-memory/` (they just ran). For every checklist item report PASS / FAIL / STALE / REGRESSED / BLOCKED / DEFERRED with file:line evidence. End with GO / NO-GO / HOLD for the requested promotion. Under 1500 words."

5. **Consolidate for the user:**
   - The candidate: branch, SHA, version string, target environment.
   - Mechanical gate result.
   - Findings per agent: CRITICAL and HIGH counts plus representative examples.
   - Open tracker issues that block the release.
   - The `launch-gate` verdict and its reasoning.
   - One-sentence recommendation with the gate or finding that drives it:
     - **ship** — no CRITICAL; HIGH triaged or deferred with a stated reason.
     - **hold** — CRITICAL present; fix and re-run.
     - **block** — CRITICAL touching a prod surface (auth bypass, secret leak, privilege escalation, data exposure). Do not ship.

6. **If GO / ship:** remind the user that releasing still needs tag, changelog (the `documentation` agent can update it in a follow-up turn) and the normal deploy path. If the repo has a prod-guard hook with an override step, remind the user of it; never perform the override yourself.
   - Backend: `firebase deploy --only functions --project <target>` runs through the deploy workflow, not from this command.

7. **If NO-GO / HOLD / block:** list blocking items in priority order, estimate which can close before the next release window, and flag those needing external input (DPIA or DPO sign-off, pen test, legal review).

This command does NOT release, deploy, or edit code, rules, docs or `../../docs/development/production-checklist.md`. Fixes and tracker updates happen in follow-up turns at the user's discretion.
