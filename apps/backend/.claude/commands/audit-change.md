---
description: Run security, code-reviewer, and bug-hunter in parallel against the current change. Use after any change that touches auth, security rules, backend handlers, secrets, infrastructure, packaging, or other sensitive flows.
---

Run a three-agent parallel audit of the current change (four when it touches a data path). More thorough than `/review-diff` because it adds `security`. Read-only.

1. **Establish the scope.**
   - If `$ARGUMENTS` is a commit range (`<base>..<head>`), the scope is exactly `git --no-pager diff <base>..<head>` (run it with `--stat` first). Do **not** add uncommitted changes, and pass the range to all three agents. If the range diff is empty, stop and say there is nothing to audit (never ask; the command may run headless).
   - Else if `$ARGUMENTS` names a path or feature, scope to that.
   - Otherwise, per repo or subproject with changes:
     - `git --no-pager diff main...HEAD --stat`
     - `git --no-pager diff` and `git --no-pager diff --cached`
   - No git repo: ask the user for the scope (folder, asset path, feature) and stop until they answer.
   - If the diff is empty: headless, stop and say there is nothing to audit; otherwise ask whether to audit the whole of functions/src/ plus the security rules instead, and stop until they confirm.
   - Note which sensitive surfaces the diff touches, and pass that list to the agents:
     - auth middleware, token issuance / validation, sessions, HMAC
     - security rules, App Check, callable / handler input validation
     - WebSocket or proxy handlers (origin check, rate limit, deadlines)
     - any output path that can leak secrets or personal data
     - infrastructure: K8s manifests, Helm values, encrypted secret files, IAM
     - dependency updates (lockfiles, manifests)
     - project risks: multi-tenant team data (membership and roles enforced in Firestore rules); personal data in notes; GDPR export and erasure; audit log integrity and data minimisation
     - data paths: firestore.rules, firestore.indexes.json, functions/src/constants/**, functions/src/schemas/**, functions/src/firestore/** (name the ones touched in the summary, step 2 adds the data review for them)

2. **Launch three agents in parallel** in a single message (four with the data review below):
   - `security` — scope: "Review <scope> for security impact. Focus on security-rule changes, input validation on every callable / handler, auth handling, App Check, secret handling (no keys in env or code), upload rollback on failure, tenant / membership scoping on every read and write, rate limiting and cost abuse, CORS, prompt injection into AI flows, personal-data logging, and multi-tenant team data (membership and roles enforced in Firestore rules); personal data in notes; GDPR export and erasure; audit log integrity and data minimisation. Known open findings in your memory: confirm, do not rediscover. Verify any CVE advisory you cite via WebFetch. Report in your standard format. Under 1000 words."
   - `code-reviewer` — scope: "Review <scope> for convention drift against `CLAUDE.md` and `.claude/rules/`: layering, naming, constants, localization, the terminology policy (copy and identifiers), reuse of existing security helpers, never-in-prod rules. Defer security and bug findings to those agents. Under 800 words."
   - `bug-hunter` — scope: "Review <scope> for latent bugs, especially ones that can become security issues: races on auth state, missing awaits, transaction misuse, idempotency gaps, clock skew in token validation, resource leaks, double-close, timezone traps, platform divergence. Under 1200 words."
   - Use the stack focus from `/review-diff` for code-reviewer and bug-hunter.
   - **Data review (when the scope touches a data path from step 1; test each repo's diff against the paths listed for that repo):** data-architect has no shell. Save the scope's diff to a scratch file outside every repo (if you cannot write files, put the diff inline in the brief), then launch `data-architect` in the same message with: "Review mode. The diff is in <file>; live facts are in <files, or none>. Review <scope> for the data layer: collections, indexes, queries, retention, storage, docs. Read-only: write nothing. Report `## Database findings`, each with severity and tag, e.g. `HIGH (Important)`. Under 1000 words." A scope that touches no data path gets no data review. The data review never holds up the other agents: run step 1's git commands on their own first, and if a data-review step cannot run here (no file writes, no shell, a sibling repo out of reach), skip that step, say so in the report, and launch the other agents as usual.
   - **Read-only check for the data review (D-14):** before the launch, snapshot every repo in scope plus the repo that holds `../../docs/architecture/data/` (the one folder data-architect can write) into scratch files outside the repos. Per repo, from its root:
     ```bash
     { git rev-parse HEAD; git stash list; } > <scratch>/<repo>-head-before.txt
     git -c core.quotePath=false ls-files -co --exclude-standard | grep -v '^\.claude/agent-memory/' \
       | while IFS= read -r f; do [ -f "$f" ] && printf '%s\n' "$f"; done > <scratch>/<repo>-files.txt
     git hash-object --stdin-paths < <scratch>/<repo>-files.txt | paste -d ' ' - <scratch>/<repo>-files.txt > <scratch>/<repo>-before.txt
     ```
     Repeat into `-after` files when all agents are done (list the files again) and `diff` each pair. Any difference is a read-only violation: report it first with the file names. Agent memory is excluded because every reviewer may update its own; gitignored files are not covered; a parallel session editing the same repo also shows up, so say so when one is running. Without a shell, skip the snapshot and say so in the report.
   - **Live facts for the data review:** when the scope touches the indexes file or the rules, first list the databases of each project on demo-team-notes (`gcloud firestore databases list --project=<id> --format="value(name)"`), then save each database's indexes (`gcloud firestore indexes composite list --database=<db> --project=<id> --format=json`, once per database) to scratch files and pass them. Never none.

3. **Verify the Important findings.** Collect every Important finding the agents (data-architect's Important database findings included) say the scope introduces, deduplicated: the defects at CRITICAL, HIGH or MEDIUM, and other findings at CRITICAL or HIGH (the agents' report rubric). If the repo has no `finding-verifier` agent, skip this step and label every Important finding "unverified". Otherwise launch one `finding-verifier` per finding, all in one message. Give each only: the scope and its base commit (the range's base, or `git merge-base main HEAD` plus a note that uncommitted work is in scope), that one finding (claim, file:line, trigger, severity), the agent that raised it, its CONFIRMED / suspected label and any run output it quoted. Launch it with the opus model for a CRITICAL finding or a `security` finding. Then:
   - REFUTED: drop it.
   - PRE-EXISTING: move it to Pre-existing.
   - UNCERTAIN: keep it as Important, labelled "unverified".
   - A severity correction: apply it and list it. If you disagree with a downgrade, keep the original severity; your reason must name a fact from the code (for example, the line that already writes a wrong value), not a judgment. A confirmed defect lowered to MEDIUM stays Important.

4. **Consolidate** into one summary:
   - First line: `Important: N` (the Important findings the scope introduces after step 3, including severities you kept; add `(U unverified)` when some are UNCERTAIN), or `Nothing to fix.` when N is 0. Second line: `Verifier: M checked, D dropped, P pre-existing, C severity changed, K kept by caller` (K not counted in C), then one line per dropped or changed finding with the verifier's reason, and per kept finding the verifier's proposed level and your reason. A verifier's `Also seen:` line goes under the nits as "unreviewed".
   - Restate the scope and the sensitive surfaces touched.
   - Important findings with file:line, CRITICAL first.
   - Cross-agent overlaps (same file:line flagged by more than one agent): call them out with both perspectives and the lead agent; they are usually the highest priority.
   - Nits: at most 3 findings that are not Important, across all agents, the most useful first, then "N more omitted".
   - Pre-existing: at most 3, one line each.
   - Recommendation: `ship` / `fix-before-merge` / `escalate` (CRITICAL touching a prod surface, e.g. "security flagged a rule regression — do not merge") / `not-deliverable`.

5. If any agent could not verify something (its `## Unverified` section, a suite it could not run), surface it explicitly. Do not paper over it with the other agents' clean reports.

6. **Do NOT fix any findings.** Read-only; fixes happen in a follow-up turn at the user's discretion.

If the diff bumps a dependency, remind the user to check that every cited CVE advisory was URL-verified; flag any advisory claimed without a source.

If the project has `/agy-review`, it runs the same change past the Gemini-side reviewers. When the user says "run the sub agents", run both commands and consolidate into one report.

For a full launch-readiness sweep use `/pre-release`.
