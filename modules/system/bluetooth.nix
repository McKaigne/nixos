{
  modules.nixos.base = {
    hardware.bluetooth = {
      enable = true;
      settings.General = {
        # Kept enabled for LE Audio BAP and battery reporting; KernelExperimental
        # narrows kernel experimental features strictly to the ISO socket UUID.
        Experimental = true;
        # Enable kernel ISO sockets for LE Audio BAP (required when Experimental = true in BlueZ 5.87+).
        KernelExperimental = "6fbaf188-05e0-496a-9885-d6ddfdb4e03e";
      };
      # Reject unbonded Classic Bluetooth HID connections (/etc/bluetooth/input.conf).
      input.General.ClassicBondedOnly = true;
    };
    # Blueman manager for advanced pairing; Noctalia's panel stays the agent.
    services.blueman.enable = true;
  };

  modules.homeManager.base = {
    # Hide blueman-applet's autostart so it doesn't duplicate Noctalia's tray and pairing prompts.
    xdg.configFile."autostart/blueman.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Hidden=true
    '';
  };
}
