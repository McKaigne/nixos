{
  modules.nixos.base = {
    config,
    lib,
    ...
  }: let
    keys = import ./_keys.nix;
    tailscaleCidr = "100.64.0.0/10,fd7a:115c:a1e0::/48";
    # Authorize only peer deploy keys (never a host's own key, which would allow
    # local root escalation via ssh root@<self>) and pin each key to its peer's
    # exact tailnet IPs. Keep from= first to satisfy the root-key assertion.
    peerDeployKeys = lib.removeAttrs keys.deployKeys [config.workstation.hostname];
    deployKeyLines =
      lib.mapAttrsToList (
        name: key: let
          fromIps = lib.concatStringsSep "," (keys.tailscaleIps.${name} or [tailscaleCidr]);
        in ''from="${fromIps}",no-port-forwarding,no-agent-forwarding,no-X11-forwarding ${key}''
      )
      peerDeployKeys;
  in {
    assertions = [
      {
        assertion = !lib.hasInfix "AAAA..." (builtins.toJSON keys);
        message = "Deploy keys in deploy/_keys.nix must contain real keys, not placeholders.";
      }
      {
        assertion = !config.services.openssh.openFirewall;
        message =
          "services.openssh.openFirewall must be false; "
          + "sshd is exposed only on tailscale0.";
      }
      {
        assertion = config.services.openssh.settings.PasswordAuthentication == false;
        message = "sshd PasswordAuthentication must be false.";
      }
      {
        assertion =
          lib.all (
            k: lib.hasPrefix "from=" k
          )
          config.users.users.root.openssh.authorizedKeys.keys;
        message = "Every root authorized key must contain a from= restriction.";
      }
    ];

    services.tailscale = {
      enable = true;
      openFirewall = true;
      useRoutingFeatures = "none";
      # Keep nixos-fw authoritative on tailscale0 instead of letting ts-input
      # accept all inbound tailnet traffic ahead of the NixOS firewall.
      extraSetFlags = ["--netfilter-mode=nodivert"];
    };

    services.openssh = {
      enable = true;
      openFirewall = false;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "prohibit-password";
        AllowUsers = ["root"];
        AllowTcpForwarding = false;
        AllowAgentForwarding = false;
        X11Forwarding = false;
      };
    };

    networking.firewall.interfaces."tailscale0".allowedTCPPorts = [22];

    users.users.root.openssh.authorizedKeys.keys = deployKeyLines;

    programs.ssh = {
      knownHosts = lib.mapAttrs (_name: publicKey: {inherit publicKey;}) keys.hostKeys;
      extraConfig = ''
        Host ${lib.concatStringsSep " " (builtins.attrNames keys.hostKeys)}
          User root
          IdentityFile ~/.ssh/deploy_ed25519
          IdentitiesOnly yes
      '';
    };
  };
}
