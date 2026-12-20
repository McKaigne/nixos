{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.nixos.kdenlive = {pkgs, ...}: {
    home-manager.sharedModules = [flakeConfig.flake.modules.homeManager.kdenlive];
    environment.systemPackages = [pkgs.kdePackages.kdenlive];
  };

  flake.modules.homeManager.kdenlive = {
    config,
    lib,
    pkgs,
    ...
  }: let
    kdenliverc = "${config.xdg.configHome}/kdenliverc";
  in {
    # Kdenlive defaults to KDE BreezeDark unless [UiSettings] ColorScheme names
    # ModusVivendiTinted (installed by appearance/qt) AND [version] marks
    # initialization complete so first-run migration does not reset it to BreezeDark.
    # Opaque UI (no crisp-glass) preserves video color-grading accuracy.
    home.activation.kdenliveTheme = lib.hm.dag.entryAfter ["writeBoundary"] ''
      kwrite=${lib.escapeShellArg "${pkgs.kdePackages.kconfig}/bin/kwriteconfig6"}
      kread=${lib.escapeShellArg "${pkgs.kdePackages.kconfig}/bin/kreadconfig6"}
      rc=${lib.escapeShellArg kdenliverc}
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p ${lib.escapeShellArg config.xdg.configHome}
      if [ -z "$("$kread" --file "$rc" --group version --key version 2>/dev/null)" ]; then
        $DRY_RUN_CMD "$kwrite" --file "$rc" --group version --key version -- ${lib.escapeShellArg pkgs.kdePackages.kdenlive.version}
      fi
      $DRY_RUN_CMD "$kwrite" --file "$rc" --group UiSettings --key ColorScheme -- "ModusVivendiTinted"
    '';
  };
}
