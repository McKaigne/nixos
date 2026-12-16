{
  flake.modules.homeManager.development = {pkgs, ...}: {
    home.packages = with pkgs; [
      ruby_3_4
      ruby-lsp
      rubocop
      sqlite
    ];
  };
}
