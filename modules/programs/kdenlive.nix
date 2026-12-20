{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.nixos.kdenlive = {pkgs, ...}: let
    # Isolate Kdenlive from the global qt6ct Fusion + Modus QSS environment so
    # it uses its genuine upstream default Qt style (KDE Breeze + Breeze Dark)
    # without custom stylesheets or palette overrides.
    kdenliveWrapped = pkgs.symlinkJoin {
      name = "kdenlive-${pkgs.kdePackages.kdenlive.version}";
      inherit (pkgs.kdePackages.kdenlive) version;
      paths = [pkgs.kdePackages.kdenlive];
      nativeBuildInputs = [pkgs.makeWrapper];
      postBuild = ''
        rm -f "$out/bin/kdenlive"
        makeWrapper ${pkgs.kdePackages.kdenlive}/bin/kdenlive \
          "$out/bin/kdenlive" \
          --unset QT_QPA_PLATFORMTHEME \
          --set QT_STYLE_OVERRIDE breeze \
          --prefix QT_PLUGIN_PATH : ${pkgs.kdePackages.breeze}/lib/qt-6/plugins \
          --prefix XDG_DATA_DIRS : ${pkgs.kdePackages.breeze}/share

        if [ -d ${pkgs.kdePackages.kdenlive}/share/applications ]; then
          rm -rf "$out/share/applications"
          mkdir -p "$out/share/applications"
          for f in ${pkgs.kdePackages.kdenlive}/share/applications/*.desktop; do
            substitute "$f" "$out/share/applications/$(basename "$f")" \
              --replace-quiet "${pkgs.kdePackages.kdenlive}/bin/kdenlive" "$out/bin/kdenlive" \
              --replace-quiet "Exec=kdenlive " "Exec=$out/bin/kdenlive "
          done
        fi
      '';
    };
  in {
    home-manager.sharedModules = [flakeConfig.flake.modules.homeManager.kdenlive];
    environment.systemPackages = [kdenliveWrapped];
  };

  flake.modules.homeManager.kdenlive = {
    config,
    lib,
    pkgs,
    ...
  }: let
    kdenliverc = "${config.xdg.configHome}/kdenliverc";
  in {
    # Clean up stale Modus Vivendi Tinted overrides from ~/.config/kdenliverc if
    # present, restoring upstream default Breeze Dark while preserving user prefs.
    home.activation.kdenliveTheme = lib.hm.dag.entryAfter ["writeBoundary"] ''
      kread="${pkgs.kdePackages.kconfig}/bin/kreadconfig6"
      kwrite="${pkgs.kdePackages.kconfig}/bin/kwriteconfig6"
      rc=${lib.escapeShellArg kdenliverc}

      if [[ -f "$rc" ]]; then
        current_scheme=$("$kread" --file "$rc" --group UiSettings --key ColorScheme 2>/dev/null || true)
        if [[ "$current_scheme" == ModusVivendiTinted* ]]; then
          $DRY_RUN_CMD "$kwrite" --file "$rc" --group UiSettings --key ColorScheme -- BreezeDark
        fi

        current_bg=$("$kread" --file "$rc" --group sdl --key window_background 2>/dev/null || true)
        if [[ "$current_bg" == "13,14,28" ]]; then
          $DRY_RUN_CMD "$kwrite" --file "$rc" --group sdl --key window_background --delete
        fi

        if [[ "$("$kread" --file "$rc" --group misc --key force_breeze 2>/dev/null || true)" == "true" ]]; then
          $DRY_RUN_CMD "$kwrite" --file "$rc" --group misc --key force_breeze --delete
        fi

        if [[ "$("$kread" --file "$rc" --group misc --key use_dark_breeze 2>/dev/null || true)" == "true" ]]; then
          $DRY_RUN_CMD "$kwrite" --file "$rc" --group misc --key use_dark_breeze --delete
        fi
      fi
    '';
  };
}
