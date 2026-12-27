{
  modules.homeManager.development = {pkgs, ...}: {
    home.packages = with pkgs; [
      nixd
      alejandra
    ];
  };
}
