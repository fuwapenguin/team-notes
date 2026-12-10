---
description: Run code-reviewer and bug-hunter in parallel against the current diff (or a named scope when there is no git). Use before opening a pull request, declaring a phase complete, or sharing a branch.
---

Run a two-agent parallel review of the current change set (three when it touches a data path). Read-only.

1. **Establish the scope.**
   - If `$ARGUMENTS` is a commit range (`<base>..<head>`), the scope is exactly `git --no-pager diff <base>..<head>` (run it with `--stat` first). Do **not** add uncommitted changes, and pass the range, not "the current diff", to both agents. If the range diff is empty, stop and say there is nothing to review.
   - Else if `$ARGUMENTS` names a path, file list, asset list or feature, scope to that.
   - Otherwise, in a git repo, from each repo or subproject with changes:
     - `git --no-pager diff main...HEAD --stat` (files changed, insert/delete counts)
     - `git --no-pager diff` (unstaged) and `git --no-pager diff --cached` (staged)
   - In a monorepo or multi-repo workspace, detect which subproject(s) are touched (cwd, recently edited files) and run the commands inside each.
   - No git repo: ask the user what to review (a folder, a feature, an asset list) and stop until they answer.
   - If the scope is empty, stop and tell the user there is nothing to review.
   - Note whether the scope touches a data path (firestore.rules, firestore.indexes.json, functions/src/constants/**, functions/src/schemas/**, functions/src/firestore/**); name the ones touched in the summary, step 2 adds the data review for them.

2. **Launch two agents in parallel** in a single message (two tool calls; three with the data review below):
   - `code-reviewer` — scope: "Review <scope> (plus any uncommitted changes, unless the scope is a commit range). Focus on convention drift against `CLAUDE.md` and `.claude/rules/` (per subproject where they exist): layering, naming, constants instead of hardcoded strings, localization (en, nl parity), the terminology policy (copy and identifiers), reuse of existing helpers, no shortcuts. Defer security and bug findings. Report in your standard format with file:line evidence. Under 800 words."
   - `bug-hunter` — scope: "Review <scope> (plus any uncommitted changes, unless the scope is a commit range) for latent bugs. Focus on async gaps and missing awaits, race conditions, null traps, resource leaks, DateTime / timezone traps, idempotency, platform divergence, and these project risks: multi-tenant team data (membership and roles enforced in Firestore rules); personal data in notes; GDPR export and erasure; audit log integrity and data minimisation. Report in your standard format with a reproduction sketch per finding. Under 1200 words."
   - Add the stack focus below to each brief.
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

   - Backend, code-reviewer: schema validation on every callable payload, `HttpsError` with stable error codes, collection constants, secrets via `defineSecret()` (never `process.env` for keys), single-region pinning, ES modules, transaction discipline, append-only collections.
   - Backend, bug-hunter: missing awaits, lost-update races, transaction misuse, silent catches, PII in logs, AI flow input/output schema mismatches (if the project has AI flows), retry / idempotency, scheduled-job clock drift, callable runtime config (memory, timeout).

3. **Verify the Important findings.** Collect every Important finding the agents (data-architect's Important database findings included) say the scope introduces, deduplicated: the defects at CRITICAL, HIGH or MEDIUM, and other findings at CRITICAL or HIGH (the agents' report rubric). If the repo has no `finding-verifier` agent, skip this step and label every Important finding "unverified". Otherwise launch one `finding-verifier` per finding, all in one message. Give each only: the scope and its base commit (the range's base, or `git merge-base main HEAD` plus a note that uncommitted work is in scope), that one finding (claim, file:line, trigger, severity), the agent that raised it, its CONFIRMED / suspected label and any run output it quoted. Launch it with the opus model for a CRITICAL finding or one about auth, access rules or secrets. Then:
   - REFUTED: drop it.
   - PRE-EXISTING: move it to Pre-existing.
   - UNCERTAIN: keep it as Important, labelled "unverified".
   - A severity correction: apply it and list it. If you disagree with a downgrade, keep the original severity; your reason must name a fact from the code (for example, the line that already writes a wrong value), not a judgment. A confirmed defect lowered to MEDIUM stays Important.

4. **Consolidate** into one summary:
   - First line: `Important: N` (the Important findings the scope introduces after step 3, including severities you kept; add `(U unverified)` when some are UNCERTAIN), or `Nothing to fix.` when N is 0. Second line: `Verifier: M checked, D dropped, P pre-existing, C severity changed, K kept by caller` (K not counted in C), then one line per dropped or changed finding with the verifier's reason, and per kept finding the verifier's proposed level and your reason. A verifier's `Also seen:` line goes under the nits as "unreviewed".
   - Restate the scope (subproject, files changed, insert/delete counts where available).
   - Important findings with file:line. If both agents flag the same line or asset for different reasons, merge them into one bullet that notes both.
   - Nits: at most 3 findings that are not Important, across both agents, the most useful first, then "N more omitted".
   - Pre-existing: at most 3, one line each.
   - A nit an agent marked suspected keeps that label; it is never asserted.
   - One-line recommendation: `ship-as-is` / `fix-before-PR` (or `fix-before-milestone` without git) / `needs-rework`.

5. **Do NOT fix any findings.** This command is read-only; the user decides what to fix in a follow-up turn.

If the scope touches security rules, auth / JWT / sessions, callable auth checks, secret handling, WebSocket origin checks, K8s / Helm / encrypted secret files, dependency bumps, or packaging / signing / plugin enablement, remind the user that `/audit-change` adds the `security` agent, which is the right call for those paths.
