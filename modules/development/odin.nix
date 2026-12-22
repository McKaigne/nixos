# Odin compiler toolchain, OLS language server, and odinfmt formatter.
# Both pkgs.odin and pkgs.ols wrap their binaries with `--set-default ODIN_ROOT`
# pointing to pkgs.odin/share (and OLS_BUILTIN_FOLDER for ols), so we intentionally
# do not export ODIN_ROOT globally — dev shells pinning another Odin version keep
# their own matching ODIN_ROOT. Native debugging (lldb/gdb) is provided by cpp.nix.
{
  flake.modules.homeManager.development = {pkgs, ...}: {
    home.packages = with pkgs; [
      odin
      ols # provides both `ols` (LSP) and `odinfmt` (formatter)
    ];
  };
}
