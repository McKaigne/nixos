{
  config,
  lib,
  ...
}: let
  host = config.flake.nixosConfigurations.hyde.config;
  system = host.workstation.system;
  pkgs = config.flake.nixosConfigurations.hyde.pkgs;
  home = host.home-manager.users.${host.workstation.username};
  files =
    lib.filterAttrs (
      name: value:
        value.enable
        && lib.hasPrefix "umbriel/" name
        && lib.hasSuffix ".toml" name
    )
    home.xdg.configFile;
  fixture = pkgs.linkFarm "umbriel-public-config" (lib.mapAttrsToList (name: value: {
    name = lib.removePrefix "umbriel/" name;
    path = value.source;
  })
  files);
in {
  flake.checks.${system} = {
    umbriel-config =
      pkgs.runCommand "umbriel-config-validated" {
        nativeBuildInputs = [home.programs.umbriel.package];
      } ''
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME"
        umbriel config validate -c ${fixture}/config.toml > diagnostics 2>&1 || {
          cat diagnostics
          exit 1
        }
        cat diagnostics
        touch "$out"
      '';
  };
}
