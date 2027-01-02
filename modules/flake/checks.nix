{
  config,
  lib,
  ...
}: let
  repoRoot = ../..;
  style = import ../appearance/_style.nix;
  checkProperties = ./check_properties.py;

  hydeHost = config.flake.nixosConfigurations.hyde.config;
  hydePkgs = config.flake.nixosConfigurations.hyde.pkgs;
  hydeHome = hydeHost.home-manager.users.${hydeHost.workstation.username};
  castorHost = config.flake.nixosConfigurations.castor.config;
  castorHome = castorHost.home-manager.users.${castorHost.workstation.username};
  system = hydeHost.workstation.system;
  emacsPkg = hydeHome.programs.emacs.finalPackage;

  homeFileToPath = pkgs: name: value:
    if value.source != null
    then value.source
    else pkgs.writeText (lib.replaceStrings ["/"] ["-"] name) value.text;

  # Build a validation check from a host's enabled xdg.configFile entries
  # matching `prefix` and `suffix`.
  mkConfigCheck = {
    hostName,
    prefix,
    suffix ? ".toml",
    name,
    nativeBuildInputs ? _: _: [],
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
      path = homeFileToPath pkgs path value;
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

  mkUmbrielCheck = hostName: let
    host = config.flake.nixosConfigurations.${hostName}.config;
    expectedBarWidth = (style.barGeometry host.workstation.screenWidth).barWidth;
    expectedOpacity = style.opacity;
  in
    mkConfigCheck {
      inherit hostName;
      name = "umbriel-${hostName}";
      prefix = "umbriel/";
      nativeBuildInputs = pkgs: home: [home.programs.umbriel.package pkgs.python3];
      validator = fixture: ''
        umbriel config validate -c ${fixture}/config.toml > diagnostics 2>&1 || {
          cat diagnostics
          exit 1
        }
        cat diagnostics
        python3 ${checkProperties} umbriel ${fixture}/config.toml ${toString expectedBarWidth} ${toString expectedOpacity}
      '';
    };

  kanataAnsiFile = hydePkgs.writeText "kanata-ansi-config.kdb" hydeHost.services.kanata.keyboards.ansi.config;
  kanataAliceExecStart = hydeHost.systemd.services.kanata-alice.serviceConfig.ExecStart;

  themeFiles = let
    xdgMatches =
      lib.filterAttrs (
        path: value:
          value.enable
          && (
            (lib.hasPrefix "darkreader/" path && lib.hasSuffix ".json" path)
            || path == "net.imput.helium/WidevineCdm/latest-component-updated-widevine-cdm"
            || path == "noctalia/palettes/modus-vivendi-tinted.json"
            || path == "kdeglobals"
            || lib.hasSuffix "/scripts/presets/interface_theme/Modus_Vivendi_Tinted.xml" path
          )
      )
      hydeHome.xdg.configFile;
    xdgDataMatches =
      lib.filterAttrs (
        path: value:
          value.enable
          && (
            (lib.hasPrefix "color-schemes/" path && lib.hasSuffix ".colors" path)
            || (lib.hasPrefix "krita/color-schemes/" path && lib.hasSuffix ".colors" path)
          )
      )
      hydeHome.xdg.dataFile;
    homeMatches =
      lib.filterAttrs (
        path: value:
          value.enable
          && (
            lib.hasSuffix "/chrome/userChrome.css" path
            || lib.hasSuffix "/chrome/userContent.css" path
          )
      )
      hydeHome.home.file;
  in
    hydePkgs.linkFarm "theme-properties-files" (
      (lib.mapAttrsToList (path: value: {
        name = "xdg/${path}";
        path = homeFileToPath hydePkgs path value;
      })
      xdgMatches)
      ++ (lib.mapAttrsToList (path: value: {
        name = "xdg-data/${path}";
        path = homeFileToPath hydePkgs path value;
      })
      xdgDataMatches)
      ++ (lib.mapAttrsToList (path: value: {
        name = "home/${path}";
        path = homeFileToPath hydePkgs path value;
      })
      homeMatches)
    );

  # Pure-Nix README.org [[file:...]] check avoids copying screenshots into /nix/store.
  readmeLinks = let
    parts = builtins.split "\\[\\[file:([^]:]+)" (builtins.readFile (repoRoot + "/README.org"));
    targets = map builtins.head (builtins.filter builtins.isList parts);
    relTargets = builtins.filter (t: !(lib.hasPrefix "/" t || lib.hasPrefix "~" t)) targets;
  in
    map (
      target:
        assert lib.assertMsg (builtins.pathExists (repoRoot + "/${target}"))
        "README.org: broken link file:${target}";
          target
    )
    relTargets;

  nixosPropsCheck = let
    checkHost = name: hostCfg: homeCfg: let
      nixosCursor = hostCfg.workstation.cursor.package;
      hmCursor = homeCfg.workstation.cursor.package;
      nixosOut = hostCfg.workstation.primaryOutput;
      hmOut = homeCfg.workstation.primaryOutput;
    in
      assert lib.assertMsg (nixosCursor != null) "${name}: nixos workstation.cursor.package is null";
      assert lib.assertMsg (hmCursor != null) "${name}: home-manager workstation.cursor.package is null";
      assert lib.assertMsg (nixosCursor.name == hmCursor.name) "${name}: cursor.package mismatch (${nixosCursor.name} != ${hmCursor.name})";
      assert lib.assertMsg (nixosOut != null) "${name}: nixos workstation.primaryOutput is null";
      assert lib.assertMsg (hmOut != null) "${name}: home-manager workstation.primaryOutput is null";
      assert lib.assertMsg (nixosOut == hmOut) "${name}: primaryOutput mismatch (${nixosOut} != ${hmOut})"; "${name}: cursor=${nixosCursor.name} primaryOutput=${nixosOut}";
    report = lib.concatStringsSep "\n" [
      (checkHost "hyde" hydeHost hydeHome)
      (checkHost "castor" castorHost castorHome)
      "readme: ${toString (builtins.length readmeLinks)} links OK"
    ];
  in
    hydePkgs.writeText "nixos-properties-checked" "${report}\n";

  emacsFiles =
    lib.filterAttrs (name: value: value.enable && lib.hasPrefix "emacs/" name)
    hydeHome.xdg.configFile;

  emacsConfig = hydePkgs.linkFarm "geomacs-config" (lib.mapAttrsToList (name: value: {
    name = lib.removePrefix "emacs/" name;
    path = homeFileToPath hydePkgs name value;
  })
  emacsFiles);

  emacsRepoSource = ../programs/emacs;
  emacsCheckScript = "${emacsRepoSource}/scripts/check.el";
in {
  flake.checks.${system} = {
    noctalia-hyde = mkNoctaliaCheck "hyde";
    noctalia-castor = mkNoctaliaCheck "castor";
    umbriel-hyde = mkUmbrielCheck "hyde";
    umbriel-castor = mkUmbrielCheck "castor";
    nixos-properties = nixosPropsCheck;

    kanata-properties =
      hydePkgs.runCommand "kanata-properties-checked" {
        nativeBuildInputs = [hydePkgs.python3 hydePkgs.gawk];
      } ''
        alice_cfg="$(printf '%s\n' ${lib.escapeShellArg kanataAliceExecStart} | awk '{for(i=1;i<=NF;i++) if($i=="--cfg"){print $(i+1); exit}}')"
        python3 ${checkProperties} kanata ${kanataAnsiFile} "$alice_cfg"
        touch "$out"
      '';

    theme-properties =
      hydePkgs.runCommand "theme-properties-checked" {
        nativeBuildInputs = [hydePkgs.python3];
      } ''
        python3 ${checkProperties} theme ${themeFiles}
        touch "$out"
      '';

    emacs-config =
      hydePkgs.runCommand "emacs-config-checked" {
        nativeBuildInputs = [hydePkgs.gnugrep hydePkgs.coreutils];
      } ''
        tmp_home="$(mktemp -d)"
        mkdir -p "$tmp_home/.config" "$tmp_home/.local/share" "$tmp_home/.local/state" "$tmp_home/.cache"
        ln -s ${emacsConfig} "$tmp_home/.config/emacs"

        set -o pipefail
        HOME="$tmp_home" \
        XDG_CONFIG_HOME="$tmp_home/.config" \
        XDG_DATA_HOME="$tmp_home/.local/share" \
        XDG_STATE_HOME="$tmp_home/.local/state" \
        XDG_CACHE_HOME="$tmp_home/.cache" \
          ${emacsPkg}/bin/emacs --batch --script ${emacsCheckScript} -- \
            --emacs-dir ${emacsRepoSource} \
            --emacs-config ${emacsConfig} \
          2>&1 | tee check.out

        grep -q '^CHECK_OK$' check.out
        touch "$out"
      '';
  };
}
