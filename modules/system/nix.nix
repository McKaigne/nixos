{
  modules.nixos.base = {
    config,
    pkgs,
    ...
  }: let
    user = config.workstation.username;
  in {
    systemd.services.nix-daemon.path = [pkgs.git];

    nix.channel.enable = false;

    documentation.nixos.enable = false;
    documentation.man.cache.enable = false;

    nix.settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      warn-dirty = true;
      auto-optimise-store = true;
      eval-cache = true;
      keep-outputs = true;
      keep-derivations = true;
      builders-use-substitutes = true;
      connect-timeout = 5;
      max-jobs = "auto";
      cores = 0;
      substituters = [
        "https://cache.nixos.org"
        "https://devenv.cachix.org"
        "https://noctalia.cachix.org"
        "https://nix-community.cachix.org"
      ];
      trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
        "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
    };

    nixpkgs.config.allowUnfree = true;

    programs.nh = {
      enable = true;
      flake = "/etc/nixos";
      clean = {
        enable = true;
        dates = "weekly";
        extraArgs = "--keep-since 14d";
      };
    };

    programs.nix-ld.enable = true;

    systemd.tmpfiles.rules = [
      "d /etc/nixos 0775 ${user} wheel -"
      "z /etc/nixos 0775 ${user} wheel -"
    ];
  };
}
