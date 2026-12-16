{config, ...}: let
  m = config.flake.modules;
  base = config.nixos.base;
in {
  # What every host gets: the base system, the user, the desktop and its
  # everyday apps. Heavier features (development, creative apps) are opt-in
  # in each host's own imports.
  flake.modules.nixos.host-common = {config, ...}: {
    imports = with m.nixos; [
      m.generic.workstation-options
      base
      user-workstation
      gtk
      qt
      cursor
      fish
      git
      cli
      librewolf
      helium
      noctalia
      boot-splash
      noctalia-greeter-package
      media-tools
      pcmanfm
      zathura
    ];
    # Per-host monitor layout for the active desktop.
    home-manager.sharedModules = [
      m.homeManager."host-${config.workstation.hostname}-display-${config.workstation.desktop}"
    ];
    nixpkgs.hostPlatform = config.workstation.system;
    networking.hostName = config.workstation.hostname;
    system.stateVersion = config.workstation.stateVersion;
  };
}
