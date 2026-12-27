{
  modules.homeManager.development = {
    config,
    lib,
    pkgs,
    ...
  }: let
    mkToolchainEnv = import ./_toolchain.nix {inherit lib;};
    goData = "${config.xdg.dataHome}/go";
    toolchain = {
      GOPATH = goData;
      GOMODCACHE = "${config.xdg.cacheHome}/go/mod";
      GOBIN = "${goData}/bin";
    };
    toolchainEnv = mkToolchainEnv {
      confName = "50-go.conf";
      vars = toolchain;
      extraFishInit = "\nfish_add_path -g ${lib.escapeShellArg "${goData}/bin"}\n";
    };
  in {
    home.packages = with pkgs; [
      go
      gopls
      gofumpt
      golangci-lint
      delve
      air
      templ
      htmx-lsp
    ];

    home.sessionPath = ["${goData}/bin"];

    inherit (toolchainEnv) xdg programs;
  };
}
