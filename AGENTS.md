# NixOS / GeoMacs Workspace Rules

- **Plain language (ISO 24495-1:2023):** Respond in ISO 24495-1:2023 plain language — short, direct sentences, active voice, everyday words, and clear structure.
- **Executable checks:** Run `nix flake check` (enforces Emacs modular layout, `keys.el` <-> `keybindings.org` parity, Meow macro/helper invariants, deferred face theming, `README.org` links, Noctalia config, and Umbriel config) plus `nix build .#nixosConfigurations.hyde.config.system.build.toplevel --no-link` before claiming work is done.
- **Commit & push:** Once changes are verified, stage, commit with a concise message, and push automatically unless the user asked to review or hold off.
