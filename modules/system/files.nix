{
  modules.nixos.base = {
    services.printing.enable = false;
    services.gvfs.enable = true;
    services.tumbler.enable = true;
    services.fstrim.enable = true;
    # A file-name index (plocate, rebuilt daily) for Emacs's locate keys,
    # SPC f l and SPC s f.
    services.locate.enable = true;
  };

  modules.homeManager.base = {config, ...}: let
    home = config.home.homeDirectory;
  in {
    # Keep XDG user directories aligned with the lowercase Developer/Domain
    # home layout so browsers and apps drop files into ~/inbox and ~/media
    # instead of recreating ~/Downloads or ~/Pictures.
    xdg.userDirs = {
      enable = true;
      createDirectories = true;
      setSessionVariables = false;
      desktop = "${home}/inbox";
      download = "${home}/inbox";
      documents = "${home}/school";
      music = "${home}/library/audio";
      pictures = "${home}/media";
      projects = "${home}/code";
      videos = "${home}/media/recordings";
      templates = "${home}/code/templates";
      publicShare = "${home}/inbox";
    };

    # GTK3 Places bookmarks (read by PCManFM's Places sidebar and GTK file
    # choosers), kept aligned with the Developer/Domain layout and Dirvish.
    xdg.configFile."gtk-3.0/bookmarks" = {
      force = true;
      text = ''
        file://${home}/inbox Inbox
        file://${home}/code Code
        file://${home}/notes Notes
        file://${home}/school School
        file://${home}/library Library
        file://${home}/media Media
        file://${home}/archive Archive
        file:///etc/nixos NixOS
      '';
    };
  };
}
