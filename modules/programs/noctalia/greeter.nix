{inputs, ...}: {
  modules.nixos.noctalia-greeter-package = {
    nixpkgs.overlays = [
      (final: _: {
        noctalia-greeter = inputs.noctalia-greeter.packages.${final.stdenv.hostPlatform.system}.default;
      })
    ];
  };

  modules.nixos."noctalia-greeter" = {
    pkgs,
    config,
    lib,
    ...
  }: let
    desktops = import ../../desktops/_metadata.nix;
    m = import ../../appearance/_modus.nix;
    palette = import ./_palette.nix;
    greeterSession = desktops.greeterSession config.workstation.desktop;

    noctaliaGreeter = pkgs.noctalia-greeter.overrideAttrs (old: {
      src = lib.cleanSourceWith {
        inherit (old) src;
        filter = path: _type: let
          base = baseNameOf path;
        in
          base != "build" && base != "build-release" && base != "build-asan";
      };
    });

    greeterSettings = {
      # greetd owns the greeter user (`services.greetd.settings.default_session.user`);
      # `greeter.toml` does not define a top-level `greeter_user` key.
      session = {
        default = greeterSession;
        last = greeterSession;
      };
      user = {
        default = config.workstation.username;
      };
      appearance = {
        scheme = "Synced";
        password_style = "random";
        hide_logo = true;
        font_family = (import ../../appearance/_style.nix).sansFont;
        # Modus Vivendi; a declared palette wins over the synced one.
        palette = palette.greeter m;
      };
      cursor = {
        theme = config.workstation.cursor.name;
        path = config.workstation.cursor.package;
        size = config.workstation.cursor.size;
      };
      keyboard = {
        layout = "us";
      };
    };
  in {
    imports = [
      inputs.noctalia-greeter.nixosModules.default
      {
        services.displayManager.noctalia-greeter = {
          enable = true;
          package = noctaliaGreeter;
          passwordless-sync-users = [config.workstation.username];
          greeter-args = "";
          settings = greeterSettings;
        };

        # The module owns greeter.toml; only the synchronized UI state is mutable.
        systemd.tmpfiles.settings."10-noctalia-greeter"."/var/lib/noctalia-greeter/sync.toml".f = {
          user = "greeter";
          group = "greeter";
          mode = "0640";
        };
      }
    ];
  };
}
