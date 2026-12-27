{
  modules.homeManager.development = {pkgs, ...}: let
    # Pin antigravity-cli explicitly to 1.5.26 for native `auto` mode
    # (added in 1.3.5, default from 1.5.7+) instead of waiting on nixpkgs.
    antigravityCli = pkgs.antigravity-cli.overrideAttrs {
      version = "1.5.26";
      src = pkgs.fetchurl {
        url = "https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.26-5842117080252416/linux-x64/cli_linux_x64.tar.gz";
        hash = "sha256-2Jwba9tVaV8QgmXet8Ukzxotk6PTJdIzdrDFPDhfkLA=";
      };
    };
  in {
    home.packages = with pkgs; [
      just
      hyperfine
      tokei
      lazydocker
      lazyrsync
      lazyssh
      usbtree
      linecast
      # AI coding agents
      claude-code
      codex
      antigravityCli
      # Zero-schema-cost token-saving agent tools
      rtk
      ast-grep
      universal-ctags
      difftastic
      whois
      dnsutils
      devenv
      evtest
    ];
  };
}
