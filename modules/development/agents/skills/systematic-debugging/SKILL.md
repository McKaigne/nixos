---
name: systematic-debugging
description: Debug a failure by reproducing deterministically, isolating the minimal trigger, reading actual source code, testing one hypothesis at a time, and fixing the root cause with a regression test. Use when a bug or test failure is unclear, or when the user says "/systematic-debugging".
---

# /systematic-debugging

Follow the steps in order. Do not guess fixes.

## Steps
1. **Reproduce deterministically.**
   Find the exact command, input, and environment that trigger the failure
   every time. Read the full first error (file, line, message).
2. **Isolate the minimal trigger.**
   Strip away unrelated flags, inputs, and config until the smallest case
   still fails.
3. **Read the actual source.**
   Open the real code paths involved (both caller and callee). Never rely
   on memory or assumptions about how a function or library behaves.
4. **Test one hypothesis at a time.**
   State one clear, falsifiable hypothesis for why the failure happens. Run
   one small experiment or check to confirm or refute it. Keep notes on
   what you ruled out.
5. **Fix the root cause and add a regression test.**
   Make the smallest fix at the source of the bug. Add a regression test (or
   use `/bug-to-property`) so the failure cannot return. Re-run the test
   and full relevant check suite.

## Rules
- Change only one variable per experiment.
- Avoid speculative patches or "trying things until it passes".
- If two attempts fail to match your hypothesis, pause and re-read the
  source instead of stacking edits.
- If a user is learning and wants to do the debugging themselves, switch to
  `/debug-coach` instead.
