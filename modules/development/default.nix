# Programming, for hosts that import `development`: per-language toolchains
# and language servers (cpp.nix, rust.nix, go.nix, zig.nix, odin.nix, python.nix,
# js.nix, lisp.nix, ruby.nix, nix.nix, shell.nix, markup.nix), direnv, and
# CLI tools. Their Home Manager half is the `development` module the files
# beside this one add to.
{config, ...}: {
  flake.modules.nixos.development = {pkgs, ...}: {
    home-manager.sharedModules = [config.flake.modules.homeManager.development];
    # Offline C/POSIX/Linux development manpages (sections 2, 3, 3p) for
    # terminal `man` and Emacs `M-x man`.
    documentation.dev.enable = true;
    environment.systemPackages = with pkgs; [
      man-pages
      man-pages-posix
    ];
  };
}
