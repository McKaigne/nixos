{
  inputs,
  config,
  ...
}: let
  m = config.flake.modules;
  mkHost = import ../_mkHost.nix {inherit inputs m;};
in {
  flake.nixosConfigurations.hyde = mkHost "hyde" {
    username = "jekyll";
    hostname = "hyde";
    stateVersion = "25.05";
    system = "x86_64-linux";

    desktop = "umbriel";
    screenWidth = 1920;

    git = {
      name = "McKaigne";
      email = "abellorchristian2007@gmail.com";
    };
  };

  flake.modules.nixos.host-hyde = {pkgs, ...}: {
    imports = with m.nixos; [
      hyde-hardware
      development
      containers
      libreoffice
      krita
      reaper
      blender
      obs
      openrgb
      gaming
    ];

    boot.initrd.kernelModules = ["amdgpu"];
    boot.kernelParams = [
      "nvme_core.default_ps_max_latency_us=0"
      "pcie_aspm=off"
      "systemd.default_device_timeout_sec=30"
    ];

    hardware.graphics = {
      enable = true;
      enable32Bit = true;
    };
    hardware.amdgpu.opencl.enable = true;
    hardware.amdgpu.overdrive.enable = true;

    # Declarative RX 7600 XT undervolt (LACT v0.10.1, config version 7).
    # Headless 4K vkmark sweep at -30 mV showed stock 165 W / 2795 MHz core /
    # 1125 MHz VRAM is the sweet spot (17865 vs 17203 stock, +3.85%, 142.8 W avg,
    # 77C peak junction); 198 W and OC core/VRAM steps scored lower and ran hotter.
    services.lact.settings = {
      version = 7;
      daemon = {
        log_level = "info";
        admin_group = "wheel";
        disable_clocks_cleanup = false;
      };
      apply_settings_timer = 5;
      gpus."1002:7480-1458:2418-0000:08:00.0" = {
        voltage_offset = -30;
      };
    };
    services.xserver.videoDrivers = ["amdgpu"];

    # DDC/CI monitor brightness.
    hardware.i2c.enable = true;
    environment.systemPackages = [pkgs.ddcutil];

    # Desktop host keeps Bluetooth off until explicitly enabled.
    hardware.bluetooth.powerOnBoot = false;

    environment.sessionVariables.XFT_DPI = "96";

    services.displayManager.noctalia-greeter.settings.output.name = "DP-1";
  };
}
