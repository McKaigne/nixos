{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.nixos.krita = {pkgs, ...}: {
    home-manager.sharedModules = [flakeConfig.flake.modules.homeManager.krita];
    environment.systemPackages = [pkgs.krita];
  };

  flake.modules.homeManager.krita = {
    config,
    lib,
    pkgs,
    ...
  }: let
    m = import ../appearance/_modus.nix;
    rgb = m.rgb;
    kdeGroup = background: alternate: {
      BackgroundNormal = rgb background;
      BackgroundAlternate = rgb alternate;
      DecorationFocus = rgb m.accent;
      DecorationHover = rgb m.hover;
      ForegroundNormal = rgb m.fg-main;
      ForegroundInactive = rgb m.fg-dim;
      ForegroundActive = rgb m.accent;
      ForegroundLink = rgb m.accent;
      ForegroundVisited = rgb m.accent2;
      ForegroundNegative = rgb m.red;
      ForegroundNeutral = rgb m.yellow-warmer;
      ForegroundPositive = rgb m.green;
    };
    kdeColors = {
      General = {
        ColorScheme = "ModusVivendiTinted";
        Name = "Modus Vivendi Tinted";
      };
      KDE.contrast = 4;
      "Colors:Window" = kdeGroup m.bg-main m.bg-dim;
      "Colors:View" = kdeGroup m.bg-main m.bg-dim;
      "Colors:Button" = kdeGroup m.bg-dim m.bg-inactive;
      "Colors:Header" = kdeGroup m.bg-dim m.bg-main;
      "Colors:Header][Inactive" = kdeGroup m.bg-main m.bg-dim;
      "Colors:Tooltip" = kdeGroup m.bg-dim m.bg-main;
      "Colors:Complementary" = kdeGroup m.bg-main m.bg-dim;
      "Colors:Selection" =
        kdeGroup m.selected m.selected
        // {
          ForegroundNormal = rgb m.on-selected;
          ForegroundActive = rgb m.on-selected;
          ForegroundInactive = rgb m.on-selected;
        };
      WM = {
        activeBackground = rgb m.bg-dim;
        activeForeground = rgb m.fg-main;
        activeBlend = rgb m.fg-main;
        inactiveBackground = rgb m.bg-main;
        inactiveForeground = rgb m.fg-dim;
        inactiveBlend = rgb m.fg-dim;
      };
    };
    # lib.generators.toINI escapes `[` and `]` inside section names, which breaks
    # KDE's `[Colors:Header][Inactive]` subgroup header.
    kritaColors =
      lib.replaceStrings ["[Colors:Header\\]\\[Inactive]"] ["[Colors:Header][Inactive]"]
      (lib.generators.toINI {} kdeColors);
    kritarc = lib.escapeShellArg "${config.xdg.configHome}/kritarc";
  in {
    # Krita scans both genericdata/color-schemes (from appearance/qt) and
    # data/krita/color-schemes; installing here keeps Krita self-contained.
    xdg.dataFile."krita/color-schemes/ModusVivendiTinted.colors".text = kritaColors;

    # Krita rewrites kritarc on exit, so seed only theme and splash keys
    # via kwriteconfig6 without owning the whole file.
    home.activation.kritaTheme = lib.hm.dag.entryAfter ["writeBoundary"] ''
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p ${lib.escapeShellArg config.xdg.configHome}
      $DRY_RUN_CMD ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file ${kritarc} --group theme --key Theme -- "Modus Vivendi Tinted"
      $DRY_RUN_CMD ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file ${kritarc} --group SplashScreen --key HideSplashAfterStartup --type bool true
    '';
  };
}
