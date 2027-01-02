{config, ...}: {
  modules.nixos.qt = {
    home-manager.sharedModules = [config.modules.homeManager.qt];
    qt = {
      enable = true;
      platformTheme = "qt5ct";
      # Leave `qt.style` null (unset `QT_STYLE_OVERRIDE`): `adwaita-dark` ignores
      # qt5ct/qt6ct's QPalette with hardcoded `#242424` grey, whereas Qt's
      # built-in `Fusion` style (configured in qt5ct.conf/qt6ct.conf) honors
      # `ModusVivendiTinted`'s `#0d0e1c` palette across Qt5 and Qt6 apps.
      style = null;
    };
  };

  modules.homeManager.qt = {
    config,
    lib,
    pkgs,
    ...
  }: let
    style = import ../_style.nix;
    m = import ../_modus.nix;
    # qt5ct/qt6ct palette, in QPalette's role order: windowText, button,
    # light, midlight, dark, mid, text, brightText, buttonText, base, window,
    # shadow, highlight, highlightedText, link, linkVisited, alternateBase,
    # noRole, toolTipBase, toolTipText, placeholderText, accent.
    qtPalette = text:
      builtins.concatStringsSep ", " [
        text m.bg-dim m.border m.bg-active m.bg-main m.bg-inactive text m.fg-main text m.bg-main m.bg-main
        m.bg-main m.selected m.on-selected m.accent m.accent2 m.bg-dim
        m.bg-main m.bg-dim m.fg-main m.fg-dim m.accent
      ];
    qtColors = pkgs.writeText "modus-vivendi-tinted.conf" ''
      [ColorScheme]
      active_colors=${qtPalette m.fg-main}
      inactive_colors=${qtPalette m.fg-main}
      disabled_colors=${qtPalette m.fg-dim}
    '';
    qss = pkgs.writeText "modus-vivendi-tinted.qss" (import ../_qss.nix);
    mkQtConf = ''
      [Appearance]
      color_scheme_path=${qtColors}
      custom_palette=true
      icon_theme=${config.gtk.iconTheme.name}
      standard_dialogs=xdgdesktopportal
      style=Fusion

      [Interface]
      stylesheets=${qss}

      [Fonts]
      fixed="${style.font},${toString style.uiFontSize},-1,5,50,0,0,0,0,0"
      general="${style.sansFont},${toString style.uiFontSize},-1,5,50,0,0,0,0,0"
    '';

    # KDE's color scheme, for Kirigami apps such as EasyEffects that read
    # kdeglobals rather than the qt5ct/qt6ct palette.
    inherit (m) rgb;
    kdeColors = import ../_kde-colors.nix m;
    # Pass lib.id as mkSectionName so KDE's `[Colors:Header][Inactive]` subgroup
    # header is not escaped (toINI itself wraps the returned string in `[...]`).
    toKdeIni = lib.generators.toINI {mkSectionName = lib.id;};
    kdeColorsFile = toKdeIni kdeColors;
  in {
    xdg.configFile = {
      "qt5ct/qt5ct.conf" = {
        text = mkQtConf;
        force = true;
      };
      "qt6ct/qt6ct.conf" = {
        text = mkQtConf;
        force = true;
      };
      kdeglobals = {
        text = kdeColorsFile;
        force = true;
      };
    };
    xdg.dataFile."color-schemes/ModusVivendiTinted.colors".text = kdeColorsFile;
    # Kirigami tints list selections faintly, which turns #483d8a into a
    # muted violet on navy-black; EasyEffects selects in white,
    # which the tint turns into a soft grey. Match Colors:Header to bg-main so
    # EasyEffects's header and body share one seamless #0d0e1c sheet.
    xdg.dataFile."color-schemes/ModusVivendiTintedEasyEffects.colors".text = toKdeIni (lib.recursiveUpdate kdeColors {
      General = {
        ColorScheme = "ModusVivendiTintedEasyEffects";
        Name = "Modus Vivendi Tinted (EasyEffects)";
      };
      "Colors:Header" = {
        BackgroundNormal = rgb m.bg-main;
      };
      "Colors:Selection" = {
        BackgroundNormal = rgb m.fg-main;
        BackgroundAlternate = rgb m.fg-main;
      };
    });

    home.activation.makeQtConfigsWritable =
      lib.hm.dag.entryAfter ["onFilesChange"]
      ''
        for f in \
          ${lib.escapeShellArg "${config.xdg.configHome}/qt5ct/qt5ct.conf"} \
          ${lib.escapeShellArg "${config.xdg.configHome}/qt6ct/qt6ct.conf"}; do
          if [ -L "$f" ]; then
            target="$(${pkgs.coreutils}/bin/readlink -f "$f")"
            case "$target" in
              /nix/store/*)
                $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp --remove-destination "$target" "$f"
                $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod u+w "$f"
                ;;
            esac
          fi
        done
      '';
  };
}
