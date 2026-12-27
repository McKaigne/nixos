---
name: superpowers
description: End-to-end engineering workflow — clarify requirements, write a minimal plan, build with red/green/refactor TDD, delegate independent work in parallel, and verify independently before claiming done. Use when starting a non-trivial feature, refactor, or bug fix, or when the user says "/superpowers".
---

# /superpowers

Follow this loop on non-trivial coding work. Keep each step small and
concrete.

## 1. Clarify and brainstorm
- Restate the goal, constraints, and what "done" means in 2–4 lines.
- Check existing code and conventions before proposing anything new.
- If a real design or UX choice is open, ask before editing.

## 2. Write a minimal plan
- List the exact files you will change and the tests or checks that prove
  each change works.
- Prefer the smallest diff that solves the whole task. Do not add speculative
  abstractions or extra scope.
- Cut any step that is not required to reach the goal.

## 3. Red / green / refactor (TDD)
1. **Red:** Write or update a failing test first. Run it and confirm it fails
   for the right reason.
2. **Green:** Write the smallest change that makes the test pass. Run it.
3. **Refactor:** Clean up duplication or naming while keeping tests green.

If the repo has no test harness for the change (for example, pure config or
docs), state the exact executable check that proves it works instead.

## 4. Parallelize independent work
- Split independent slices across subagents or swarm workers only when they
  do not edit the same files.
- Give each worker exact file ownership, constraints, and verification
  commands.
- Integrate their outputs yourself before moving to verification.

## 5. Independent verification
- Never claim done from memory or from an author's summary alone.
- Run the real build, test, or lint commands (or have a verifier check the
  diff and run them).
- Report exact commands run and their results, including any warnings or
  failures.

## Guardrails
- Do not skip red or verification steps to save time.
- Stop and report if a command fails twice for the same unclear reason;
  switch to `/systematic-debugging`.
- Keep changes inside the requested scope.
