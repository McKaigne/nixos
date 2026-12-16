{
  flake.modules.nixos.containers = {pkgs, ...}: {
    virtualisation.podman = {
      enable = true;
      dockerCompat = true;
      # Keep the rootful Docker-compatible socket disabled so the user cannot
      # trivially escalate via /run/podman/podman.sock; use the rootless user socket.
      dockerSocket.enable = false;
      defaultNetwork.settings.dns_enabled = true;
    };

    systemd.user.sockets.podman.wantedBy = ["sockets.target"];

    # Point Docker-compatible tools (docker-compose, lazydocker, etc.) at the
    # rootless user socket. Set in Home Manager rather than NixOS
    # environment.sessionVariables because pam_env runs before pam_systemd sets
    # XDG_RUNTIME_DIR; babelfish and environment.d both expand ${XDG_RUNTIME_DIR}.
    home-manager.sharedModules = [
      {
        home.sessionVariables.DOCKER_HOST = "unix://\${XDG_RUNTIME_DIR}/podman/podman.sock";
        systemd.user.sessionVariables.DOCKER_HOST = "unix://\${XDG_RUNTIME_DIR}/podman/podman.sock";
      }
    ];

    environment.systemPackages = with pkgs; [
      podman-compose
      docker-compose
      dockerfile-language-server
      docker-compose-language-service
      hadolint
    ];
  };
}
