# Shared environment.d + Fish fallback generator for language toolchains.
# Ignored by import-tree (leading _).
{lib}: {
  confName,
  vars,
  extraFishInit ? "",
}: {
  xdg.configFile."environment.d/${confName}".text =
    lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: "${name}=${value}") vars) + "\n";

  # Cover Fish sessions started outside systemd without replacing a dev shell's
  # explicit toolchain selection.
  programs.fish.shellInit =
    lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: ''
        if not set -q ${name}
          set -gx ${name} ${lib.escapeShellArg value}
        end
      '')
      vars)
    + extraFishInit;
}
