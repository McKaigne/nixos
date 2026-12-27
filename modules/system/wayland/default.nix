{
  modules.nixos.base = {pkgs, ...}: {
    security.polkit.enablePkexecWrapper = true;
    services.accounts-daemon.enable = true;
    environment.systemPackages = [pkgs.xwayland];
  };
}
