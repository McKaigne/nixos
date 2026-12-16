{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.nixos.onlyoffice = {pkgs, ...}: {
    home-manager.sharedModules = [
      flakeConfig.flake.modules.homeManager.onlyoffice
    ];
    environment.systemPackages = [pkgs.onlyoffice-desktopeditors];
  };

  # The interface in Modus Vivendi Tinted: the theme sits in OnlyOffice's own themes
  # folder, which it reads at startup, and UITheme names that file (a local
  # theme is selected by file, not id). titlebar=system drops OnlyOffice's own
  # window buttons; Umbriel draws no title bar, so the window has none.
  flake.modules.homeManager.onlyoffice = {lib, ...}: let
    m = import ../../appearance/_modus.nix;
    roles = {
      primary = m.accent;
      on_primary = m.on-accent;
      tertiary = m.accent3;
      on_tertiary = m.on-accent;
      error = m.red;
      surface = m.bg-main;
      surface_container_lowest = m.bg-main;
      surface_container_low = m.bg-dim;
      surface_container = m.bg-dim;
      surface_container_high = m.bg-inactive;
      surface_container_highest = m.bg-active;
      on_surface = m.fg-main;
      on_surface_variant = m.fg-dim;
      outline = m.border;
      outline_variant = m.bg-inactive;
      terminal_normal_red = m.red;
      terminal_normal_green = m.green;
      terminal_normal_yellow = m.yellow;
      terminal_normal_blue = m.blue;
      terminal_bright_red = m.red-intense;
      terminal_bright_green = m.green-intense;
      terminal_bright_yellow = m.yellow-intense;
      terminal_bright_blue = m.blue-intense;
    };
    alphas = ["0.03" "0.08" "0.14" "0.4" "0.6" "0.7" "0.85" "0.95"];
    fills =
      lib.concatLists (lib.mapAttrsToList (role: color:
        [
          {
            from = "{{colors.${role}.default.hex}}";
            to = color;
          }
        ]
        ++ map (a: {
          from = "{{colors.${role}.default.rgba | set_alpha: ${a}}}";
          to = m.rgba color a;
        })
        alphas)
      roles);
    theme =
      builtins.replaceStrings (map (f: f.from) fills) (map (f: f.to) fills)
      (builtins.readFile ./uitheme.json);
  in {
    xdg.configFile."onlyoffice/DesktopEditors.conf" = {
      text = ''
        [General]
        UITheme=modus-vivendi-tinted.json
        titlebar=system
      '';
      force = true;
    };

    xdg.dataFile."onlyoffice/desktopeditors/uithemes/modus-vivendi-tinted.json".text =
      assert lib.assertMsg (!lib.hasInfix "{{" theme) "uitheme.json has an unfilled color";
        theme;
  };
}
