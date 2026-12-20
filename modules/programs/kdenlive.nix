{config, ...}: let
  flakeConfig = config;
  m = import ../appearance/_modus.nix;
in {
  flake.modules.nixos.kdenlive = {pkgs, ...}: let
    # Targeted QSS polish on top of Breeze Qt6: keeps Modus's opaque #0d0e1c / #1d2235
    # surfaces, subtle #2b3045 hairlines, #483d8a active pills, and #45605e hover
    # across KDDockWidgets tabs, Audio Mixer buttons, toolbar toggles, and scrollbars.
    kdenliveQss = pkgs.writeText "modus-kdenlive.qss" ''
      QMainWindow::separator, QSplitter::handle {
        background-color: ${m.bg-inactive};
        width: 2px;
        height: 2px;
      }
      QLineEdit, QTextEdit, QPlainTextEdit, QAbstractSpinBox, QComboBox {
        selection-background-color: ${m.bg-region};
        selection-color: ${m.fg-main};
      }
      QMenuBar {
        background-color: ${m.bg-main};
        color: ${m.fg-main};
        border-bottom: 1px solid ${m.bg-inactive};
      }
      QMenuBar::item {
        background: transparent;
        padding: 4px 8px;
        border-radius: 4px;
      }
      QMenuBar::item:selected {
        background-color: ${m.hover};
        color: ${m.fg-main};
      }
      QPushButton {
        background-color: ${m.bg-dim};
        color: ${m.fg-main};
        border: 1px solid ${m.bg-inactive};
        border-radius: 4px;
        padding: 3px 8px;
      }
      QPushButton:hover {
        background-color: ${m.hover};
        border: 1px solid ${m.border};
      }
      QPushButton:checked {
        background-color: ${m.selected};
        color: ${m.fg-main};
        border: 1px solid ${m.accent};
      }
      QPushButton:disabled {
        color: ${m.fg-dim};
        background-color: ${m.bg-main};
        border: 1px solid ${m.bg-dim};
      }
      QMenuBar QPushButton {
        background-color: ${m.bg-dim};
        color: ${m.fg-alt};
        border: 1px solid ${m.bg-inactive};
        border-radius: 4px;
        padding: 2px 10px;
        margin: 2px 1px;
      }
      QMenuBar QPushButton:hover {
        background-color: ${m.hover};
        color: ${m.fg-main};
        border: 1px solid ${m.hover};
      }
      QToolBar {
        background-color: ${m.bg-main};
        border: none;
        border-bottom: 1px solid ${m.bg-inactive};
        spacing: 3px;
        padding: 2px 4px;
      }
      QToolButton {
        background-color: transparent;
        color: ${m.fg-main};
        border: 1px solid transparent;
        border-radius: 4px;
        padding: 3px 6px;
      }
      QToolButton:hover {
        background-color: ${m.hover};
        border: 1px solid ${m.hover};
      }
      QToolButton:checked {
        background-color: ${m.selected};
        color: ${m.fg-main};
        border: 1px solid ${m.accent};
      }
      QMenu {
        background-color: ${m.bg-dim};
        color: ${m.fg-main};
        border: 1px solid ${m.bg-inactive};
        padding: 4px;
      }
      QMenu::item {
        background-color: transparent;
        padding: 4px 20px 4px 10px;
        border-radius: 4px;
      }
      QMenu::item:selected {
        background-color: ${m.hover};
        color: ${m.fg-main};
      }
      QMenu::separator {
        height: 1px;
        background-color: ${m.bg-inactive};
        margin: 4px 6px;
      }
      QToolTip {
        background-color: ${m.bg-dim};
        color: ${m.fg-main};
        border: 1px solid ${m.bg-inactive};
        padding: 4px 6px;
      }
      QTabBar {
        background-color: ${m.bg-dim};
      }
      QTabBar::tab {
        background-color: ${m.bg-dim};
        color: ${m.fg-dim};
        border: 1px solid ${m.bg-inactive};
        border-bottom: none;
        border-top-left-radius: 4px;
        border-top-right-radius: 4px;
        padding: 4px 10px;
        margin-right: 2px;
      }
      QTabBar::tab:hover {
        background-color: ${m.hover};
        color: ${m.fg-main};
      }
      QTabBar::tab:selected {
        background-color: ${m.selected};
        color: ${m.fg-main};
        border: 1px solid ${m.accent};
        border-bottom: none;
      }
      QDockWidget::title {
        background-color: ${m.bg-dim};
        color: ${m.fg-alt};
        padding: 4px 8px;
        border-bottom: 1px solid ${m.bg-inactive};
      }
      QScrollBar:horizontal, QScrollBar:vertical {
        background: ${m.bg-main};
        border: none;
      }
      QScrollBar:horizontal {
        height: 10px;
      }
      QScrollBar:vertical {
        width: 10px;
      }
      QScrollBar::handle:horizontal, QScrollBar::handle:vertical {
        background: ${m.bg-inactive};
        border-radius: 4px;
        min-width: 24px;
        min-height: 24px;
      }
      QScrollBar::handle:hover {
        background: ${m.hover};
      }
      QScrollBar::add-line, QScrollBar::sub-line,
      QScrollBar::add-page, QScrollBar::sub-page {
        background: none;
        border: none;
      }
    '';

    # Override appearance/qt's qt5ct+Fusion setup for Kdenlive alone so KDE
    # Breeze Qt6 renders modern flat widgets and KColorSchemeManager loads
    # ModusVivendiTintedKdenlive.colors cleanly without qt6ct interference.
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
          --prefix QT_PLUGIN_PATH : "${pkgs.kdePackages.breeze}/lib/qt-6/plugins" \
          --add-flags "-stylesheet ${kdenliveQss}"
        if [ -d "$out/share/applications" ]; then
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
    rgb = m.rgb;
    kdeGroup = background: alternate: {
      BackgroundNormal = rgb background;
      BackgroundAlternate = rgb alternate;
      DecorationFocus = rgb m.accent;
      DecorationHover = rgb m.hover;
      ForegroundNormal = rgb m.fg-main;
      ForegroundInactive = rgb m.fg-dim;
      ForegroundActive = rgb m.accent;
      ForegroundLink = rgb m.accent;
      ForegroundVisited = rgb m.accent2;
      ForegroundNegative = rgb m.red;
      ForegroundNeutral = rgb m.yellow-warmer;
      ForegroundPositive = rgb m.green;
    };
    kdenliveColors =
      lib.replaceStrings ["[Colors:Header\\]\\[Inactive]"] ["[Colors:Header][Inactive]"]
      (lib.generators.toINI {} {
        General = {
          ColorScheme = "ModusVivendiTintedKdenlive";
          Name = "Modus Vivendi Tinted (Kdenlive)";
        };
        # Lower contrast (2 vs qt's 4) avoids Breeze shifting dark button/header
        # fills into washed-out grey bands.
        KDE.contrast = 2;
        "Colors:Window" = kdeGroup m.bg-main m.bg-dim;
        "Colors:View" = kdeGroup m.bg-main m.bg-dim;
        "Colors:Button" = kdeGroup m.bg-dim m.bg-inactive;
        "Colors:Header" = kdeGroup m.bg-main m.bg-dim;
        "Colors:Header][Inactive" = kdeGroup m.bg-main m.bg-dim;
        "Colors:Tooltip" = kdeGroup m.bg-dim m.bg-main;
        "Colors:Complementary" = kdeGroup m.bg-main m.bg-dim;
        "Colors:Selection" =
          kdeGroup m.selected m.selected
          // {
            ForegroundNormal = rgb m.on-selected;
            ForegroundActive = rgb m.on-selected;
            ForegroundInactive = rgb m.on-selected;
          };
        WM = {
          activeBackground = rgb m.bg-dim;
          activeForeground = rgb m.fg-main;
          activeBlend = rgb m.fg-main;
          inactiveBackground = rgb m.bg-main;
          inactiveForeground = rgb m.fg-dim;
          inactiveBlend = rgb m.fg-dim;
        };
      });
    kdenliverc = "${config.xdg.configHome}/kdenliverc";
  in {
    xdg.dataFile."color-schemes/ModusVivendiTintedKdenlive.colors".text = kdenliveColors;

    # Kdenlive defaults to KDE BreezeDark unless [UiSettings] ColorScheme names
    # ModusVivendiTintedKdenlive AND [version] marks initialization complete so
    # first-run migration does not reset it. Opaque UI (no crisp-glass) and
    # [sdl] window_background preserve video color-grading accuracy.
    home.activation.kdenliveTheme = lib.hm.dag.entryAfter ["writeBoundary"] ''
      kwrite=${lib.escapeShellArg "${pkgs.kdePackages.kconfig}/bin/kwriteconfig6"}
      kread=${lib.escapeShellArg "${pkgs.kdePackages.kconfig}/bin/kreadconfig6"}
      rc=${lib.escapeShellArg kdenliverc}
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p ${lib.escapeShellArg config.xdg.configHome}
      if [ -z "$("$kread" --file "$rc" --group version --key version 2>/dev/null)" ]; then
        $DRY_RUN_CMD "$kwrite" --file "$rc" --group version --key version -- ${lib.escapeShellArg pkgs.kdePackages.kdenlive.version}
      fi
      $DRY_RUN_CMD "$kwrite" --file "$rc" --group UiSettings --key ColorScheme -- "ModusVivendiTintedKdenlive"
      $DRY_RUN_CMD "$kwrite" --file "$rc" --group misc --key force_breeze --type bool true
      $DRY_RUN_CMD "$kwrite" --file "$rc" --group misc --key use_dark_breeze --type bool true
      $DRY_RUN_CMD "$kwrite" --file "$rc" --group sdl --key window_background -- ${lib.escapeShellArg (rgb m.bg-main)}
    '';
  };
}
