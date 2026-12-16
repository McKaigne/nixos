{
  nixos.base = {
    networking.networkmanager = {
      enable = true;
      dns = "systemd-resolved";
    };

    # Opportunistic DoT + allow-downgrade DNSSEC upgrades LAN/DHCP resolvers
    # automatically while staying compatible with Tailscale MagicDNS (100.100.100.100
    # split-DNS over org.freedesktop.resolve1, which does not serve DoT/DNSSEC)
    # and captive portals.
    services.resolved = {
      enable = true;
      settings.Resolve = {
        DNSOverTLS = "opportunistic";
        DNSSEC = "allow-downgrade";
        LLMNR = false;
      };
    };

    services.fstrim.enable = true;
  };
}
