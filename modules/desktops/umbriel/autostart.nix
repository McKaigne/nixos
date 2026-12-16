{
  flake.modules.homeManager."desktop-umbriel" = {
    pkgs,
    lib,
    ...
  }: let
    noctalia = lib.getExe pkgs.noctalia;
  in {
    programs.umbriel.settings.general.autostart = [
      noctalia
    ];
  };
}
