{
  flake.modules.nixos.onlyoffice = {pkgs, ...}: {
    environment.systemPackages = [pkgs.onlyoffice-desktopeditors];
  };
}
