{
  modules.homeManager.development = {
    lib,
    pkgs,
    ...
  }: let
    # Pre-generate direnv's Fish hook at build time to avoid forking on startup.
    direnvInit = pkgs.runCommand "direnv-fish-init.fish" {} ''
      ${pkgs.direnv}/bin/direnv hook fish > $out
    '';
  in {
    programs.direnv = {
      enable = true;
      enableFishIntegration = false;
      enableGitIntegration = true;
      nix-direnv.enable = true;
    };

    programs.fish.interactiveShellInit = lib.mkAfter ''
      if not functions -q __direnv_export_eval
          source ${direnvInit}
      end
    '';
  };
}
