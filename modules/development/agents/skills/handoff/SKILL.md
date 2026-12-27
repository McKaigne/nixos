---
name: handoff
description: Write or read a compact context-reset handoff note so a fresh session can continue work without re-reading everything. Use when the user says "/handoff", "/resume", or wants to pass active work to a new session.
---

# /handoff and /resume

Keep session continuity across context resets with one short, factual note.

## `/handoff` (writing the note)
Save the note only where the user asks, or print it in your reply if they do
not name a file. Keep it under ~60 lines. Include these exact headings:

```markdown
## Goal
One or two sentences stating the task and what "done" means.

## Decisions Made
- Short bullet per agreed choice and why.

## Files Changed & Git State
- Branch / HEAD commit / dirty files (run `git status -sb`).
- Exact file paths changed and a one-line summary of each.

## Verified Facts
- Exact commands run and their real pass/fail output.
- Do not include guesses or unverified claims.

## Open Pitfalls
- Known blockers, failing checks, flaky behavior, or constraints not to break.

## Exact Next Step
The single concrete action the next session should take first.
```

Rules when writing:
- Run `git status -sb` before filling `Files Changed & Git State`.
- Record only facts you verified in this session.
- Omit long logs, code dumps, and prose.

## `/resume` (reading the note)
1. Read the handoff note in full.
2. Run `git status -sb` (and `git diff --stat` if needed) to confirm the
   working tree still matches the note.
3. Report any mismatch between the note and the actual tree before editing.
4. Start directly on `Exact Next Step`. Do not re-read files unless you need
   to edit them or verify a detail.
