{
  flake.modules.homeManager.development = {pkgs, ...}: {
    home.packages = with pkgs; [
      bash-language-server
      shellcheck
      shfmt
    ];
  };
}
