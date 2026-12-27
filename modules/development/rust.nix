{
  modules.homeManager.development = {
    lib,
    pkgs,
    ...
  }: let
    mkToolchainEnv = import ./_toolchain.nix {inherit lib;};
    toolchainEnv = mkToolchainEnv {
      confName = "50-rust.conf";
      vars = {
        RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
      };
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
    xdg = {
      dataFile."rust-doc".source = "${pkgs.rustc.doc}/share/doc/docs/html";
      inherit (toolchainEnv.xdg) configFile;
    };

    inherit (toolchainEnv) programs;
  };
}
