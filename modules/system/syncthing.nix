# Syncthing keeps notes, writing, school, library, media, archive, code/learning and
# /var/lib/wallpapers identical on hyde and castor, continuously, whenever both
# are on Tailscale (an offline machine catches up when it comes back). Edit
# code/learning on one machine at a time so live .git metadata never
# conflicts. Files the other machine replaces or deletes are kept 14 days in
# each folder's .stversions (trash can).
# Peer to peer over Tailscale only: no global discovery, no relays.
# Each machine's identity key lives in ~/.local/state/syncthing (not in the
# store); the IDs below are their public halves.
let
  devices = {
    hyde = "DGEOLLU-2C7K56D-TH5APDM-OGWSRQN-X3OYFJN-NGSCPGE-JXP65HJ-DKNL6AW";
    castor = "24FF3EJ-72TZYCG-SWJTCRJ-T2MYUYR-3BLSQLD-NOJ25RK-U3M3G3C-KTBR7A2";
  };
  folders = ["notes" "writing" "school" "library" "media" "archive"];

  # Build output and caches are regenerated on each machine; syncing them
  # would only churn. (?d) lets Syncthing delete them with their parent.
  ignores = ''
    (?d).direnv
    (?d).devenv
    (?d)build
    (?d)result
    (?d)result-*
    (?d).cache
    (?d)node_modules
    (?d)target
    (?d)__pycache__
  '';

  extraIgnores = {
    archive = ''
      /Catalist-TUI
    '';
    writing = ''
      (?d).build
    '';
  };

  # Extra ephemeral build/LSP artifacts specific to the 11 language suites.
  learningIgnores = ''
    (?d).zig-cache
    (?d)zig-out
    (?d).cpplings
    (?d).odinlings
    (?d).pytest_cache
    (?d)compile_flags.txt
    (?d)compile_commands.json
    (?d)*.o
    (?d)*.fasl
    (?d)*.class
    (?d)*.jar
  '';
in {
  modules.nixos.base = {
    config,
    lib,
    ...
  }: let
    user = config.workstation.username;
    home = config.users.users.${user}.home;
    peers = lib.removeAttrs devices [config.workstation.hostname];
  in {
    services.syncthing = {
      enable = true;
      inherit user;
      group = config.users.users.${user}.group;
      dataDir = home;
      configDir = "${home}/.local/state/syncthing";
      overrideDevices = true;
      overrideFolders = true;
      settings = {
        devices =
          lib.mapAttrs (name: id: {
            inherit id;
            addresses = ["tcp://${name}:22000"];
          })
          peers;
        folders = lib.mapAttrs (_: folder:
          folder
          // {
            devices = lib.attrNames peers;
            versioning = {
              type = "trashcan";
              params.cleanoutDays = "14";
            };
          }) ({
            # Same path on both machines, so wallpaper paths match.
            wallpapers = {
              id = "wallpapers";
              path = "/var/lib/wallpapers";
            };
            # Language learning suite; .stignore strips .direnv and build caches.
            learning = {
              id = "learning";
              path = "${home}/code/learning";
            };
          }
          // lib.genAttrs folders (name: {
            id = lib.toLower name;
            path = "${home}/${name}";
          }));
        options = {
          globalAnnounceEnabled = false;
          localAnnounceEnabled = false;
          relaysEnabled = false;
          natEnabled = false;
          urAccepted = -1;
        };
        # Keep GUI TLS disabled on 127.0.0.1 (relying on local GUI password auth):
        # nixpkgs syncthing-init.service builds curl URLs as `${cfg.guiAddress}${path}`
        # without an https:// scheme, so gui.tls = true breaks syncthing-init.
        gui.tls = false;
      };
    };
    networking.firewall.interfaces."tailscale0" = {
      allowedTCPPorts = [22000];
      allowedUDPPorts = [22000];
    };

    home-manager.sharedModules = [
      {
        home.file =
          lib.listToAttrs (map (name:
            lib.nameValuePair "${name}/.stignore" {
              text = ignores + (extraIgnores.${name} or "");
            })
          folders)
          // {
            "code/learning/.stignore".text = ignores + learningIgnores;
          };
      }
    ];
  };
}
