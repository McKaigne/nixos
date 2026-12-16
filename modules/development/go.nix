{
  flake.modules.homeManager.development = {
    config,
    lib,
    pkgs,
    ...
  }: let
    goData = "${config.xdg.dataHome}/go";
    toolchain = {
      GOPATH = goData;
      GOMODCACHE = "${config.xdg.cacheHome}/go/mod";
      GOBIN = "${goData}/bin";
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

    xdg.configFile."environment.d/50-go.conf".text =
      lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: "${name}=${value}") toolchain) + "\n";

    # Cover Fish sessions started outside systemd without replacing a dev shell's
    # explicit Go environment.
    programs.fish.shellInit =
      lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: ''
          if not set -q ${name}
            set -gx ${name} ${lib.escapeShellArg value}
          end
        '')
        toolchain)
      + "\nfish_add_path -g ${lib.escapeShellArg "${goData}/bin"}\n";
  };
}
