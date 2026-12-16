{
  flake.modules.homeManager.development = {
    lib,
    pkgs,
    ...
  }: let
    toolchain = {
      RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
    };
  in {
    home.packages = with pkgs; [
      cargo
      rustc
      clippy
      rustfmt
      rust-analyzer
      rustlings
      rustc.doc
    ];

    # Offline Rust Book, Rust by Example, Reference, Nomicon, and std docs
    # pinned to the active rustc toolchain.
    xdg.dataFile."rust-doc".source = "${pkgs.rustc.doc}/share/doc/docs/html";

    xdg.configFile."environment.d/50-rust.conf".text =
      lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: "${name}=${value}") toolchain) + "\n";

    # Cover Fish sessions started outside systemd without replacing a dev shell's
    # explicit toolchain selection.
    programs.fish.shellInit = lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: ''
        if not set -q ${name}
          set -gx ${name} ${lib.escapeShellArg value}
        end
      '')
      toolchain);
  };
}
