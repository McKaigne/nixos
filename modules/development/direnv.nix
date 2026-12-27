{
  modules.homeManager.development = {
    programs.direnv = {
      enable = true;
      enableFishIntegration = false;
      enableGitIntegration = true;
      nix-direnv.enable = true;
    };
  };
}
