{config, ...}: let
  flakeConfig = config;
in {
  modules.nixos.krita = {pkgs, ...}: {
    home-manager.sharedModules = [flakeConfig.modules.homeManager.krita];
    environment.systemPackages = [pkgs.krita];
  };

  modules.homeManager.krita = {
    config,
    lib,
    pkgs,
    ...
  }: let
    m = import ../appearance/_modus.nix;
    kdeColors = (import ../appearance/_kde-colors.nix) m;
    converge = import ../lib/_converge.nix {inherit pkgs lib;};
    kritaColors = lib.generators.toINI {mkSectionName = name: "[${name}]";} kdeColors;
  in {
    # Krita scans both genericdata/color-schemes (from appearance/qt) and
    # data/krita/color-schemes; installing here keeps Krita self-contained.
    xdg.dataFile."krita/color-schemes/ModusVivendiTinted.colors".text = kritaColors;

    # Krita rewrites kritarc on exit, so converge only theme and splash keys.
    home.activation.kritaTheme = lib.hm.dag.entryAfter ["writeBoundary"] (
      converge.ini {
        path = "${config.xdg.configHome}/kritarc";
        sections = {
          theme.Theme = "Modus Vivendi Tinted";
          SplashScreen.HideSplashAfterStartup = "true";
        };
        label = "Krita theme";
      }
    );
  };
}
