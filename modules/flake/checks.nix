{
  config,
  lib,
  ...
}: let
  repoRoot = ../..;

  # Build a validation check from a host's enabled xdg.configFile entries
  # matching `prefix` and `suffix`.
  mkConfigCheck = {
    hostName,
    prefix,
    suffix ? ".toml",
    name,
    nativeBuildInputs ? [],
    validator,
  }: let
    host = config.flake.nixosConfigurations.${hostName}.config;
    pkgs = config.flake.nixosConfigurations.${hostName}.pkgs;
    home = host.home-manager.users.${host.workstation.username};
    files =
      lib.filterAttrs (
        path: value:
          value.enable
          && lib.hasPrefix prefix path
          && lib.hasSuffix suffix path
      )
      home.xdg.configFile;
    fixture = pkgs.linkFarm "${name}-config" (lib.mapAttrsToList (path: value: {
      name = lib.removePrefix prefix path;
      path =
        if value.source != null
        then value.source
        else pkgs.writeText (lib.replaceStrings ["/"] ["-"] path) value.text;
    })
    files);
  in
    pkgs.runCommand "${name}-checked" {
      nativeBuildInputs = nativeBuildInputs pkgs home;
    } ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      ${validator fixture}
      touch "$out"
    '';

  mkNoctaliaCheck = hostName:
    mkConfigCheck {
      inherit hostName;
      name = "noctalia-${hostName}";
      prefix = "noctalia/";
      nativeBuildInputs = pkgs: _: [pkgs.noctalia pkgs.gnugrep];
      validator = fixture: ''
        noctalia config validate ${fixture} > diagnostics 2>&1 || {
          cat diagnostics
          exit 1
        }
        cat diagnostics
        if grep -E 'unknown setting|unknown section' diagnostics; then
          exit 1
        fi
      '';
    };

  mkUmbrielCheck = hostName:
    mkConfigCheck {
      inherit hostName;
      name = "umbriel-${hostName}";
      prefix = "umbriel/";
      nativeBuildInputs = _: home: [home.programs.umbriel.package];
      validator = fixture: ''
        umbriel config validate -c ${fixture}/config.toml > diagnostics 2>&1 || {
          cat diagnostics
          exit 1
        }
        cat diagnostics
      '';
    };

  hydeHost = config.flake.nixosConfigurations.hyde.config;
  hydePkgs = config.flake.nixosConfigurations.hyde.pkgs;
  hydeHome = hydeHost.home-manager.users.${hydeHost.workstation.username};
  system = hydeHost.workstation.system;
  emacsPkg = hydeHome.programs.emacs.finalPackage;

  emacsFiles =
    lib.filterAttrs (
      name: value:
        value.enable && lib.hasPrefix "emacs/" name
    )
    hydeHome.xdg.configFile;

  emacsConfig = hydePkgs.linkFarm "geomacs-config" (lib.mapAttrsToList (name: value: {
    name = lib.removePrefix "emacs/" name;
    path =
      if value.source != null
      then value.source
      else hydePkgs.writeText (lib.replaceStrings ["/"] ["-"] name) value.text;
  })
  emacsFiles);

  # Scope the Emacs check source to only README.org, modules/programs/emacs,
  # and the exact paths referenced by README.org [[file:...]] links so
  # unrelated edits never invalidate the Emacs check cache.
  emacsRepoSource = lib.fileset.toSource {
    root = repoRoot;
    fileset = lib.fileset.unions [
      (repoRoot + "/README.org")
      (repoRoot + "/install.sh")
      (repoRoot + "/assets/default-wallpaper.jpg")
      (repoRoot + "/assets/screenshots/01-desktop.jpg")
      (repoRoot + "/assets/screenshots/05-geomacs-gtd.jpg")
      (repoRoot + "/assets/screenshots/07-terminal-cli.jpg")
      (repoRoot + "/assets/screenshots/08-librewolf.jpg")
      (repoRoot + "/assets/screenshots/09-files-media.jpg")
      (repoRoot + "/assets/screenshots/11-spicetify.jpg")
      (repoRoot + "/assets/screenshots/13-overview.jpg")
      (repoRoot + "/assets/screenshots/14-clean.jpg")
      (repoRoot + "/assets/screenshots/workflow-notes.gif")
      (repoRoot + "/assets/screenshots/workflow-programming.gif")
      (repoRoot + "/modules/appearance/_style.nix")
      (repoRoot + "/modules/appearance/cursor")
      (repoRoot + "/modules/appearance/gtk")
      (repoRoot + "/modules/appearance/icons")
      (repoRoot + "/modules/desktops/umbriel")
      (repoRoot + "/modules/hosts/castor")
      (repoRoot + "/modules/hosts/hyde")
      (repoRoot + "/modules/programs/btop")
      (repoRoot + "/modules/programs/cli")
      (repoRoot + "/modules/programs/emacs")
      (repoRoot + "/modules/programs/fish")
      (repoRoot + "/modules/programs/foot")
      (repoRoot + "/modules/programs/helium")
      (repoRoot + "/modules/programs/imv")
      (repoRoot + "/modules/programs/libreoffice")
      (repoRoot + "/modules/programs/librewolf")
      (repoRoot + "/modules/programs/noctalia")
      (repoRoot + "/modules/programs/obs")
      (repoRoot + "/modules/programs/pcmanfm")
      (repoRoot + "/modules/programs/spicetify")
      (repoRoot + "/modules/programs/zathura")
      (repoRoot + "/modules/system/audio.nix")
      (repoRoot + "/modules/system/kanata.nix")
    ];
  };

  emacsCheckScript = emacsRepoSource + "/modules/programs/emacs/scripts/check.el";
in {
  flake.checks.${system} = {
    noctalia-hyde = mkNoctaliaCheck "hyde";
    noctalia-castor = mkNoctaliaCheck "castor";
    umbriel-hyde = mkUmbrielCheck "hyde";
    umbriel-castor = mkUmbrielCheck "castor";

    emacs-config =
      hydePkgs.runCommand "emacs-config-checked" {
        nativeBuildInputs = [hydePkgs.gnugrep hydePkgs.coreutils];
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

        tmp_home="$(mktemp -d)"
        mkdir -p "$tmp_home/.config" "$tmp_home/.local/share" "$tmp_home/.local/state" "$tmp_home/.cache"
        ln -s ${emacsConfig} "$tmp_home/.config/emacs"

        set -o pipefail
        HOME="$tmp_home" \
        XDG_CONFIG_HOME="$tmp_home/.config" \
        XDG_DATA_HOME="$tmp_home/.local/share" \
        XDG_STATE_HOME="$tmp_home/.local/state" \
        XDG_CACHE_HOME="$tmp_home/.cache" \
          "$emacs_bin" --batch --script ${emacsCheckScript} -- \
            --repo ${emacsRepoSource} \
            --emacs-config ${emacsConfig} \
          2>&1 | tee check.out

        grep -q '^CHECK_OK$' check.out
        touch "$out"
      '';
  };
}
