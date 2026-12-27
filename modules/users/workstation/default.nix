{config, ...}: let
  m = config.modules;
  avatar = ../../../assets/avatar.jpg;
in {
  modules.generic.workstation-options = ./_options.nix;

  modules.nixos.user-workstation = {config, ...}: let
    user = config.workstation.username;
  in {
    home-manager.users.${user}.imports = [m.homeManager.user-workstation];

    users.users.${user} = {
      isNormalUser = true;
      description = user;
      # ddcutil uses active-seat uaccess ACLs from hardware.i2c / openrgb udev
      # rules rather than persistent i2c group membership.
      extraGroups = [
        "networkmanager"
        "wheel"
        "video"
        "audio"
        "render"
        "bluetooth"
      ];
    };

    # Account avatar for the greeter and Noctalia.
    systemd.tmpfiles.rules = [
      "d /var/lib/AccountsService/icons 0755 root root -"
      "d /var/lib/AccountsService/users 0755 root root -"
      "C+ /var/lib/AccountsService/icons/${user} 0644 root root - ${avatar}"
      "f+ /var/lib/AccountsService/users/${user} 0644 root root - [User]\\nIcon=/var/lib/AccountsService/icons/${user}\\nSession=\\nXSession=\\n"
    ];
  };
  modules.homeManager.user-workstation = {config, ...}: {
    imports = with m.homeManager; [
      emacs
      foot
      microfetch
      icons
      bitwarden
      btop
      mpv
      spicetify
      imv
    ];
    home = {
      username = config.workstation.username;
      homeDirectory = "/home/${config.workstation.username}";
      stateVersion = config.workstation.stateVersion;
      # Emacs: a new window on the daemon that closes when you finish the
      # file (C-x #, or C-c C-c in a commit message).
      sessionVariables = {
        EDITOR = "emacsclient";
        VISUAL = "emacsclient";
        TERMINAL = "foot";
      };
      file = {
        ".face" = {
          source = avatar;
          force = true;
        };
        ".face.icon" = {
          source = avatar;
          force = true;
        };
      };
    };
    # Also for apps started by systemd or the compositor, not only shells.
    systemd.user.sessionVariables = {
      EDITOR = "emacsclient";
      VISUAL = "emacsclient";
    };
    programs.home-manager.enable = true;
  };
}
