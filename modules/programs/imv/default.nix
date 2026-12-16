{
  flake.modules.homeManager.imv = let
    m = import ../../appearance/_modus.nix;
  in {
    programs.imv = {
      enable = true;
      # Modus Vivendi's background behind the image.
      settings.options.background = m.bare m.bg-main;
    };
  };
}
