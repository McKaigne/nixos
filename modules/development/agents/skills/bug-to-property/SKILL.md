---
name: bug-to-property
description: Turn a bug into a failing invariant or property test first, confirm it fails, fix the root cause, and prove the property holds. Use when fixing a bug that could recur, or when the user says "/bug-to-property".
---

# /bug-to-property

Do not patch a bug blindly. Turn the failure into a durable check that
prevents it from coming back.

## Steps
1. **State the violated invariant.**
   Write one plain sentence naming the rule the code broke (for example:
   "round-tripping parse then format preserves all keys" or "every entry in
   `keys.el` has a matching row in `keybindings.org`").
2. **Add a failing property or invariant test.**
   Encode that rule in the repo's existing test or check framework (property
   test, fuzz case, table check, or flake check). Keep it focused on the
   invariant, not just one hardcoded input.
3. **Confirm it fails.**
   Run the new test against the unfixed code and observe the failure. Make
   sure it fails for the violated invariant, not a syntax or setup error.
4. **Fix the root cause.**
   Change the underlying code so the invariant holds across all inputs, not
   only the single reproducer. Keep the diff minimal.
5. **Prove it passes.**
   Re-run the new test and the relevant existing test suite. Confirm zero
   warnings or regressions, then report the exact command and output.

## Rules
- Never weaken the invariant just to make the test pass.
- Do not delete or skip the test after the fix.
- If the repo cannot express a full property test cheaply, write the
  broadest deterministic invariant check its harness supports.
