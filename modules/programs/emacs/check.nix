{
  config,
  lib,
  ...
}: let
  host = config.flake.nixosConfigurations.hyde.config;
  system = host.workstation.system;
  pkgs = config.flake.nixosConfigurations.hyde.pkgs;
  home = host.home-manager.users.${host.workstation.username};
  emacsPkg = home.programs.emacs.finalPackage;

  # Collect only the generated .config/emacs files from home-manager so the
  # batch check runs against the exact configuration that will be activated.
  emacsFiles =
    lib.filterAttrs (
      name: value:
        value.enable && lib.hasPrefix "emacs/" name
    )
    home.xdg.configFile;

  emacsConfig = pkgs.linkFarm "geomacs-config" (lib.mapAttrsToList (name: value: {
    name = lib.removePrefix "emacs/" name;
    path =
      if value.source != null
      then value.source
      else pkgs.writeText (lib.replaceStrings ["/"] ["-"] name) value.text;
  })
  emacsFiles);

  # Full repo snapshot so README.org [[file:...]] links resolve cleanly.
  repoSnapshot = ../../..;
in {
  flake.checks.${system} = {
    emacs-config =
      pkgs.runCommand "emacs-config-checked" {
        nativeBuildInputs = [pkgs.python3 pkgs.gnugrep pkgs.coreutils];
      } ''
        emacs_bin="${emacsPkg}/bin/emacs"
        # Extract the unwrapped emacs-pgtk-with-packages binary programmatically
        # when bin/emacs is a wrapper script (never hardcode store hashes).
        if head -c 2 "$emacs_bin" | grep -q '^#!'; then
          unwrapped="$(grep -oE '/nix/store/[^ "'"'"'`]+emacs[^ "'"'"'`]*' "$emacs_bin" | head -n 1 || true)"
          if [ -n "$unwrapped" ] && [ -x "$unwrapped" ]; then
            emacs_bin="$unwrapped"
          fi
        fi

        python3 ${./check_emacs.py} \
          --repo ${repoSnapshot} \
          --emacs "$emacs_bin" \
          --emacs-config ${emacsConfig}

        touch "$out"
      '';
  };
}
