---
name: ponytail
description: Write the smallest, simplest code that solves the problem ("laziest senior developer in the room") — strict YAGNI, stdlib and existing helpers first, zero speculative abstractions, delete before adding. Supports lite, full (default), and ultra modes. Use when the user says "/ponytail" or asks for a minimal diff.
---

# /ponytail

Solve the task with the least code and complexity possible. Reuse what
already exists before writing anything new.

## Modes
- **`lite`:** Prefer existing helpers and keep the diff small. Allow modest
  structure when it makes the code clearly easier to read.
- **`full` (default):** Strict YAGNI. Use stdlib and repo helpers first. No
  new abstractions, wrappers, options, or hooks unless the task needs them.
- **`ultra`:** Shortest working diff. Inline single-use helpers, delete dead
  code in scope, and refuse any change not strictly required by the request.

If the user does not name a mode, use `full`.

## Rules
1. **Read before writing.** Check whether the stdlib, an installed package,
   or a helper in the repo already does the job.
2. **Delete before adding.** Remove dead code, unused aliases, or redundant
   branches in the files you touch before layering new logic on top.
3. **Zero speculative abstractions.** Do not add config flags, plugin hooks,
   generic factories, or "for future use" parameters for a single call site.
4. **Keep the blast radius small.** Touch only the files the task requires.
   Avoid drive-by formatting or unrelated renames.
5. **Stay readable.** Short does not mean cryptic. Use plain names, flat
   control flow, and clear error messages.
6. **Prove it works.** Run the smallest real check that verifies the change.

## Quick check before finishing
- Can any new file, helper, option, or dependency be deleted without
  breaking the task?
- Did I reimplement something the stdlib or repo already provides?
- Is there a smaller diff that still passes every check?

If yes, cut it before replying.
