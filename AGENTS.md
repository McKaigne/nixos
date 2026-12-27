# NixOS / GeoMacs Workspace Rules

- **Plain language (ISO 24495-1:2023):** Respond in ISO 24495-1:2023 plain language — short, direct sentences, active voice, everyday words, and clear structure.
- **Executable checks:** Run `nix flake check` (enforces Emacs modular layout, `keys.el` <-> `keybindings.org` parity, Meow macro/helper invariants, deferred face theming, `README.org` links, Noctalia config, and Umbriel config) plus `nix build .#nixosConfigurations.hyde.config.system.build.toplevel --no-link` before claiming work is done.
- **Zero-warning gate:** Treat Nix evaluation warnings, Home Manager backup/conflict warnings, and script/check warnings as defects; fix them instead of ignoring them.
- **Single source of truth:** Derive repeated host, key, color, cursor, and convergence settings from shared options/helpers (`workstation.*`, `modules/lib/_converge.nix`, `_keys.nix`, `_modus.nix`) instead of copying values across modules.
- **Minimal check inputs:** Scope flake check derivations with `lib.fileset` to only the files each check reads so unrelated edits do not invalidate check caches.
- **Prune dead code/hooks:** When changing a feature or option, remove unused aliases, env vars, duplicate settings, and obsolete hooks/comments in the same change.
- **Commit & push:** Once changes are verified, stage, commit with a concise message, and push automatically unless the user asked to review or hold off.
