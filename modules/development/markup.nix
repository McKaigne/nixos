{
  flake.modules.homeManager.development = {pkgs, ...}: {
    home.packages = with pkgs; [
      prettier
      yaml-language-server
      taplo
      marksman
    ];
  };
}
