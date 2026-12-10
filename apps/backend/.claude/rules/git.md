---
# no paths: git applies to every session, not to a file type
---

# Git: must-read rules

- Commit only when the user asks. Stage files by name; never `git add -A`, `git add .` or `git commit -a`.
- Never discard uncommitted work: no `git checkout -- <path>`, `git restore`, `git reset --hard`,
  `git clean -f` or `git stash drop` on it. If it must go, ask the user.
- Never force-push or delete `main` or `staging` (the protect-prod hook blocks it); on your own
  branch use `--force-with-lease`.
- Never skip hooks (`--no-verify`) or bypass signing; if a hook fails, fix the cause.
- No secrets or credential files in a commit (tracked non-secret config such as
  `.env.<project>` with public values is fine); check `git --no-pager diff --cached` before committing.
- Interactive flags (`rebase -i`, `add -p`) do not work here; use non-interactive forms.
