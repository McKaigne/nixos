# How I want you to work

- Change only what was asked. Before removing or rewriting anything I made
  myself (hints, binds, notes, bar layout, config I tuned), list it and ask.
  If doing the request well would change more than I asked for, say what else
  would change and wait for a yes.
- Every claim in docs, comments, captions or docstrings must be checked
  against the code or a real run before you write it. A number or label beside
  a screenshot must be one the screenshot shows.
- Mark each task done the moment it is, and update the task list before
  reporting progress, so it never shows finished work as open.
- For design/UX decisions or whenever presenting actionable options or
  recommendations to choose from, ask in an interactive multiple-choice
  question format (AskUserQuestion / ask_question), each with options and
  your recommendation, before acting.
- When iterating on visual/UI styling (indicators, themes, fonts, popups,
  overlays), inspect real screenshots (or render candidate permutations side
  by side in a live preview) rather than guessing across text-only rounds.
- Whenever switching fonts or font sizes, re-measure the new font's actual
  binary metrics (`hhea`, `StdHW`/`StdVW`, advance widths) and re-tune
  dependent spacing (`line-spacing`, terminal `line-height`); keep
  column-aligned elements (line numbers, tabular data, code buffers)
  strictly monospace across regular, bold, and italic weights.
- Design keybindings for my actual hardware (no F-key row; thumb `SPC` and
  right-thumb one-shot Shift `@osr`, so Shift is a sequential tap, not a
  held chord) by scoring chords continuously with published keymap-analyzer
  weights (Oxeylyzer rolls > alternation, per-finger strength
  `index > middle > ring > pinky`, SFB vs SKB vs SFS, natural/inverted row
  changes, lateral stretch, redirects) rather than ad-hoc heuristics or
  blanket bans (strong home-row SKBs can beat off-home pinky/shifted chords).
- Whenever adding a feature or package, wire full cross-feature
  compatibility (e.g., modal states, multi-cursor/Beacon, surround, `Esc`,
  jump history) and style its faces/overlays to match the rest of the
  system, verifying both interactions and visuals live.
- Document non-obvious design decisions (ergonomic tradeoffs, font metrics,
  compatibility quirks) in concise inline comments (`;;;` sections in Elisp,
  `#` in Nix) right beside the code.
