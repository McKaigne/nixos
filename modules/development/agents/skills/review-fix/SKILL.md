---
name: review-fix
description: Review the current changes, fix every real finding (minor ones too), build, then commit and push. Use when the user says "/review-fix", "review and fix", "code review then fix them all", or "review, fix and commit". For a review where the user picks which findings to fix, use /code-review instead.
---

# /review-fix

The user's usual flow is `/code-review`, then "fix them all", then "commit and
push". This skill does all three in one go.

## 1. Review
Invoke the `code-review` skill with the Skill tool on the uncommitted changes
(or the last commit if the tree is clean). Wait for its findings.

## 2. Check each finding
Read the code each finding points at, and check any library behaviour it
claims against the installed source. Sort the findings into:
- **real**: a bug, a missing guard or a clear inefficiency. Fix it.
- **does not apply**: deliberate choices the user made (dropped keys, a
  removed feature), or a claim that turns out false. Don't fix these, but give
  a one-line reason for each in the report.

Fix the minor ones too; the user has asked for "even the minor ones" more
than once.

## 3. Fix
- Match the surrounding code: its naming, comment density and idiom.
- Don't touch what the user made themselves (hints, binds, notes, bar
  layout). If a fix would change those, ask first.
- If a fix brings back a bug that was fixed before (e.g. Emacs stuck keys
  after closing a popup), keep the version that worked and report that.

## 4. Test
Run the code you changed, not just a build:
- `/etc/nixos`: `nix build .#nixosConfigurations.hyde.config.system.build.toplevel --no-link`,
  plus `castor` if its modules changed, and `.#checks.x86_64-linux.noctalia-config`
  if Noctalia modules changed. For Emacs Lisp, load the changed file in a batch
  Emacs from that build and exercise the fixed commands.
- Catalist: build and run its tests with `CATALIST_CSV` set to a temp file.
- Barya: `go vet ./...` and `go build ./...`.

If a test fails, fix it or report it with its output. Never report a fix as
done without having run it.

## 5. Commit and push
- Commit only the files this skill changed; leave other uncommitted work
  alone. End the message with the attribution lines from the system reminder.
- `/etc/nixos`: push without asking (its CLAUDE.md says so).
- Other repos: commit locally, then ask before pushing unless that project's
  CLAUDE.md or memory says otherwise.

## 6. Report
Briefly: what was fixed (one line each), what was skipped and why, the
commit hash, and exactly what applies the change (`nr`, `nrc`, `nrh`,
`er`, a logout, or nothing).
