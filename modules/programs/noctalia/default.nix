{
  inputs,
  config,
  ...
}: {
  flake.modules.nixos."noctalia" = {
    home-manager.sharedModules = [config.flake.modules.homeManager."noctalia"];
    # Built against this system's nixpkgs, not the flake's own: Noctalia loads
    # the system's PAM modules (lock screen) and graphics driver at runtime, and
    # they need the same glibc. That rules out noctalia.cachix.org's build.
    nixpkgs.overlays = [
      (final: _: {
        noctalia = final.callPackage (inputs.noctalia.outPath + "/nix/package.nix") {rev = "local";};
      })
    ];
  };
  flake.modules.homeManager.noctalia = {
    config,
    pkgs,
    ...
  }: let
    modus = import ../../appearance/_modus.nix;
    # Noctalia's roles from a Modus palette (Vivendi dark, Operandi light).
    roles = m: {
      primary = m.accent;
      on_primary = m.on-accent;
      secondary = m.accent2;
      on_secondary = m.on-accent;
      tertiary = m.accent3;
      on_tertiary = m.on-accent;
      error = m.red;
      on_error = m.on-accent;
      surface = m.bg-main;
      on_surface = m.fg-main;
      surface_container = m.bg-dim;
      on_surface_variant = m.fg-dim;
      outline_variant = m.bg-inactive;
      shadow = m.bg-main;
      hover = m.hover;
      on_hover = m.fg-main;
      terminal = let
        names = ["black" "red" "green" "yellow" "blue" "magenta" "cyan" "white"];
        pick = offset: builtins.listToAttrs (builtins.genList (i: {
            name = builtins.elemAt names i;
            value = builtins.elemAt m.ansi (offset + i);
          })
          8);
      in {
        normal = pick 0;
        bright = pick 8;
        foreground = m.fg-main;
        background = m.bg-main;
        selection_fg = m.fg-main;
        selection_bg = m.bg-region;
        cursor_text = m.bg-main;
        cursor = m.fg-main;
      };
    };
  in {
    home.packages = [pkgs.noctalia];

    xdg.configFile = {
      "noctalia/palettes" = {
        source = ./palettes;
        recursive = true;
      };
      "noctalia/palettes/modus-vivendi-tinted.json".text = builtins.toJSON {
        version = 2;
        base = "Modus";
        dark = roles modus;
        light = roles modus.operandi;
      };
    };
  };
}
