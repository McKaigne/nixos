{
  # Papirus-Dark with grey folders, so they don't compete with the violet
  # accent. GTK and Qt (appearance/qt) both use it.
  flake.modules.homeManager."icons" = {pkgs, ...}: let
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme.override {color = "grey";};
    };
  in {
    gtk = {
      inherit iconTheme;
      gtk2 = {inherit iconTheme;};
    };
  };
}
