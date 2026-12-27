{
  inputs,
  config,
  ...
}: let
  m = config.modules;
in {
  modules.nixos.base = {
    config,
    lib,
    ...
  }: {
    imports = [inputs.home-manager.nixosModules.home-manager];
    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      backupFileExtension = "backup";
      overwriteBackup = true;
      extraSpecialArgs = {inherit inputs;};
      sharedModules = [
        m.generic.workstation-options
        {workstation = config.workstation;}
      ];
    };
    systemd.services."home-manager-${config.workstation.username}".serviceConfig.TimeoutStartSec =
      lib.mkForce "30m";
  };
}
