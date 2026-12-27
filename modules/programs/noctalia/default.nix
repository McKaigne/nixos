{
  inputs,
  config,
  ...
}: {
  modules.nixos."noctalia" = {
    home-manager.sharedModules = [config.modules.homeManager."noctalia"];
    # Built against this system's nixpkgs, not the flake's own: Noctalia loads
    # the system's PAM modules (lock screen) and graphics driver at runtime, and
    # they need the same glibc. That rules out noctalia.cachix.org's build.
    nixpkgs.overlays = [
      (final: _: {
        noctalia = final.callPackage (inputs.noctalia.outPath + "/nix/package.nix") {rev = "local";};
      })
    ];
  };
  modules.homeManager.noctalia = {pkgs, ...}: let
    modus = import ../../appearance/_modus.nix;
    palette = import ./_palette.nix;
  in {
    home.packages = [pkgs.noctalia];

    xdg.configFile."noctalia/palettes/modus-vivendi-tinted.json".text = builtins.toJSON {
      version = 2;
      base = "Modus";
      dark = palette.shell modus;
      light = palette.shell modus.operandi;
    };
  };
}
