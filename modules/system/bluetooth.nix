{
  nixos.base = {
    hardware.bluetooth = {
      enable = true;
      settings.General = {
        Experimental = true;
        # Enable kernel ISO sockets for LE Audio BAP (required when Experimental = true in BlueZ 5.87+).
        KernelExperimental = "6fbaf188-05e0-496a-9885-d6ddfdb4e03e";
      };
    };
    # Blueman manager for advanced pairing; Noctalia's panel stays the agent.
    services.blueman.enable = true;
  };

  homeManager.base = {
    # Hide blueman-applet's autostart so it doesn't duplicate Noctalia's tray and pairing prompts.
    xdg.configFile."autostart/blueman.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Hidden=true
    '';
  };
}
