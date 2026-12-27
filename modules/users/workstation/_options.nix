{lib, ...}: let
  desktops = import ../../desktops/_metadata.nix;
in {
  options.workstation = {
    username = lib.mkOption {
      type = lib.types.str;
      description = "Primary user account name.";
    };

    hostname = lib.mkOption {
      type = lib.types.str;
      description = "Networking hostname.";
    };

    stateVersion = lib.mkOption {
      type = lib.types.str;
      default = "25.05";
      description = "NixOS / home-manager stateVersion";
    };

    system = lib.mkOption {
      type = lib.types.str;
      default = "x86_64-linux";
      description = "Nixpkgs system string";
    };

    desktop = lib.mkOption {
      type = lib.types.enum desktops.names;
      default = "umbriel";
      description = "Active compositor / desktop session";
    };

    screenWidth = lib.mkOption {
      type = lib.types.nullOr lib.types.int;
      default = 1920;
      description = "Logical width of the main output; lets the bar match a lone centered window.";
    };

    primaryOutput = lib.mkOption {
      type = lib.types.str;
      default = "DP-1";
      description = "Primary monitor output name (used by greeter and desktop layout).";
    };

    cursor = {
      size = lib.mkOption {
        type = lib.types.int;
        default = 24;
        description = "Default cursor size in logical pixels.";
      };

      name = lib.mkOption {
        type = lib.types.str;
        default = "Posy_Cursor";
        description = "Default cursor theme name.";
      };
    };

    git = {
      name = lib.mkOption {
        type = lib.types.str;
        default = "McKaigne";
        description = "Git user.name";
      };

      email = lib.mkOption {
        type = lib.types.str;
        default = "abellorchristian2007@gmail.com";
        description = "Git user.email";
      };

      signingKey = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "OpenPGP signing key id; commits are signed only when set";
      };
    };
  };
}
