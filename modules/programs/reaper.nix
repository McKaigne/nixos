{
  flake.modules.nixos.reaper = {pkgs, ...}: {
    environment.systemPackages = [pkgs.reaper];
  };
}
