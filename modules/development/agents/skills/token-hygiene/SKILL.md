---
name: token-hygiene
description: Save context tokens during coding sessions by compressing verbose command output with rtk, searching structurally with ast-grep and universal-ctags, reading bounded line ranges, batching parallel tool calls, and avoiding heavy MCP servers. Use when the user says "/token-hygiene" or during long sessions.
---

# /token-hygiene

Keep the context window clean and small. Every extra token you pull in is
re-sent on later turns.

## Rules
1. **Compress verbose output with `rtk`.** Wrap noisy shell, test, build,
   and git commands with `rtk` (for example `rtk git status`,
   `rtk git diff`, `rtk test ...`) so boilerplate is stripped while failures
   and key lines stay.
2. **Search structurally before reading files.** Use `ast-grep` for syntax
   patterns, `ctags` (`universal-ctags`) for symbol locations, `rg` for text
   hits, and `difft` (`difftastic`) for syntax-aware diffs instead of
   dumping whole files into context.
3. **Read bounded ranges.** Always pass `StartLine` and `EndLine` when you
   only need one function or section. Read a whole file only when it is
   small or you truly need all of it.
4. **Batch parallel tool calls.** Issue independent reads, searches, and
   edits in the same turn instead of one round-trip per call.
5. **Never re-read unchanged files.** Reuse what is already in context.
   Re-read only after an edit, a conflict, or when checking a new range.
6. **Prefer CLI tools over heavy MCP servers.** Plain CLI binaries add zero
   standing tool-schema overhead to every turn.

## When to skip compression
- When a failure needs exact raw output to diagnose, re-run only the failing
  command without `rtk` and cap output (for example `| tail -n 80`).
- Do not truncate error lines needed to find the root cause.
