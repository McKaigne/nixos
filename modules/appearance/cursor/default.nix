{config, ...}: let
  flakeConfig = config;
in {
  modules.generic."cursor" = {
    lib,
    pkgs,
    ...
  }: {
    options.workstation.cursor.package = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Cursor theme package, also used by the greeter.";
    };
  };

  modules.nixos.cursor = {
    config,
    pkgs,
    ...
  }: {
    imports = [flakeConfig.modules.generic.cursor];
    # Posy's cursor; other variants in the package: Posy_Cursor_Black,
    # Posy_Cursor_Mono, Posy_Cursor_Mono_Black, Posy_Cursor_Strokeless.
    workstation.cursor.package = pkgs.posy-cursors;
    environment.systemPackages = [config.workstation.cursor.package];
    home-manager.sharedModules = [flakeConfig.modules.homeManager.cursor];
  };

  modules.homeManager.cursor = {
    config,
    pkgs,
    ...
  }: let
    inherit (config.workstation.cursor) name package size;

    defaultIndex = pkgs.writeText "cursor-index.theme" ''
      [Icon Theme]
      Name=Default
      Inherits=${name}
    '';
  in {
    imports = [flakeConfig.modules.generic.cursor];

    home.sessionVariables = {
      XCURSOR_SIZE = toString size;
      XCURSOR_THEME = name;
    };

    home.file.".icons/default/index.theme".source = defaultIndex;

    gtk.cursorTheme = {
      inherit name package size;
    };

    xdg.dataFile."icons/default/index.theme".source = defaultIndex;

    xresources.properties = {
      "Xcursor.theme" = name;
      "Xcursor.size" = size;
    };
  };
}
