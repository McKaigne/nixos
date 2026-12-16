{
  inputs,
  config,
  ...
}: let
  m = config.flake.modules;
  mkHost = import ../_mkHost.nix {inherit inputs m;};
in {
  flake.nixosConfigurations.castor = mkHost "castor" {
    username = "pollux";
    hostname = "castor";
    stateVersion = "25.05";
    system = "x86_64-linux";

    desktop = "umbriel";
    screenWidth = 1920;

    git = {
      name = "McKaigne";
      email = "abellorchristian2007@gmail.com";
    };
  };

  flake.modules.nixos.host-castor = {pkgs, ...}: {
    imports = with m.nixos; [
      castor-hardware
      development
      containers
      onlyoffice
      krita
      kdenlive
      blender
      obs
    ];

    # Castor's firmware keeps putting its own disk entry first, and that
    # entry starts \EFI\BOOT\BOOTX64.EFI; GRUB installs itself there.
    boot.loader.grub.efiInstallAsRemovable = true;
    boot.loader.efi.canTouchEfiVariables = false;

    boot.kernelParams = [
      "nowatchdog"
      "i915.enable_fbc=1"
    ];

    boot.extraModprobeConfig = ''
      options snd_hda_intel power_save=1 power_save_controller=Y
    '';

    boot.kernel.sysctl = {
      "vm.dirty_writeback_centisecs" = 6000;
      "vm.dirty_expire_centisecs" = 6000;
      "vm.dirty_ratio" = 20;
      "vm.dirty_background_ratio" = 5;
    };

    networking.networkmanager.wifi = {
      powersave = true;
      # Stable hashed MAC per connection rather than leaking the hardware BSSID/MAC.
      macAddress = "stable";
    };

    services.thermald.enable = true;
    services.upower.enable = true;

    # Suspend on lid-close when on battery, but only lock on AC so overnight
    # agents, nrc deploys, and Syncthing keep running with the lid shut.
    services.logind.settings.Login = {
      HandleLidSwitch = "suspend";
      HandleLidSwitchExternalPower = "lock";
    };

    hardware.graphics = {
      enable = true;
      extraPackages = with pkgs; [
        intel-media-driver
        libvdpau-va-gl
      ];
    };
    environment.sessionVariables = {
      LIBVA_DRIVER_NAME = "iHD";
      XFT_DPI = "96";
    };

    services.displayManager.noctalia-greeter.settings.output.name = "eDP-1";
  };
}
