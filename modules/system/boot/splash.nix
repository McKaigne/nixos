{
  flake.modules.nixos."boot-splash" = {pkgs, ...}: {
    # adi1090x's spinner_alt, alone out of the whole collection.
    boot.plymouth = {
      enable = true;
      theme = "spinner_alt";
      themePackages = [(pkgs.adi1090x-plymouth-themes.override {selected_themes = ["spinner_alt"];})];
    };

    # Quiet boot: only the splash, no kernel or systemd status lines (systemd
    # still prints a unit that fails or hangs).
    boot.consoleLogLevel = 3;
    boot.kernelParams = [
      "quiet"
      "udev.log_level=3"
      "rd.udev.log_level=3"
      "systemd.show_status=auto"
      "rd.systemd.show_status=auto"
    ];
  };
}
