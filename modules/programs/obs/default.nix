{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.nixos.obs = {pkgs, ...}: {
    home-manager.sharedModules = [flakeConfig.flake.modules.homeManager.obs];
    programs.obs-studio = {
      enable = true;
      plugins = with pkgs.obs-studio-plugins; [
        obs-vaapi
        obs-vkcapture
      ];
    };
  };

  flake.modules.homeManager.obs = {
    config,
    lib,
    pkgs,
    ...
  }: let
    m = import ../../appearance/_modus.nix;

    # Native OBS 33 Yami variant theme (.ovt) in Modus Vivendi Tinted (opaque).
    # Variant themes inherit all layout metrics, icons, and Idian/widget rules
    # from Yami.obt while overriding palette variables and targeted QSS rules.
    theme = ''
      @OBSThemeMeta {
          name: 'Modus Vivendi Tinted';
          id: 'com.obsproject.Yami.ModusVivendiTinted';
          extends: 'com.obsproject.Yami';
          dark: 'true';
      }

      @OBSThemeVars {
          /* Modus Semantic Palette */
          --blue1: ${m.blue-warmer};
          --blue2: ${m.blue};
          --blue3: ${m.blue-intense};
          --blue4: ${m.bg-blue-intense};
          --blue5: ${m.bg-blue-subtle};
          --blue6: ${m.bg-dim};

          --red1: ${m.red-cooler};
          --red2: ${m.red};
          --red3: ${m.red-intense};
          --red4: ${m.bg-red-intense};
          --red5: #5e131b;
          --red6: ${m.bg-red-nuanced};

          --pink1: ${m.magenta-warmer};
          --pink2: ${m.magenta};
          --pink3: ${m.magenta-intense};
          --pink4: ${m.selected};
          --pink5: ${m.bg-dim};
          --pink6: ${m.bg-main};

          --teal1: ${m.cyan-warmer};
          --teal2: ${m.cyan};
          --teal3: ${m.cyan-cooler};
          --teal4: ${m.hover};
          --teal5: #2c403e;
          --teal6: #182625;

          --purple1: ${m.accent};
          --purple2: ${m.magenta-cooler};
          --purple3: ${m.selected};
          --purple4: ${m.selected};
          --purple5: #352c66;
          --purple6: #231e47;

          --green1: ${m.green-intense};
          --green2: ${m.green};
          --green3: ${m.green-cooler};
          --green4: #1f6e33;
          --green5: #144a23;
          --green6: ${m.bg-added};

          --yellow1: ${m.yellow-warmer};
          --yellow2: ${m.yellow};
          --yellow3: ${m.yellow-cooler};
          --yellow4: #8a7500;
          --yellow5: #574a00;
          --yellow6: ${m.bg-changed};

          --grey1: ${m.border};
          --grey2: ${m.bg-active};
          --grey3: ${m.bg-active};
          --grey4: ${m.bg-inactive};
          --grey5: ${m.bg-dim};
          --grey6: ${m.bg-dim};
          --grey7: ${m.bg-main};
          --grey8: ${m.bg-main};

          --white1: ${m.fg-main};
          --white2: ${m.fg-alt};
          --white3: ${m.fg-alt};
          --white4: ${m.fg-dim};
          --white5: ${m.fg-dim};

          --black1: #000000;
          --black2: ${m.bg-main};
          --black3: ${m.bg-dim};
          --black4: ${m.bg-inactive};
          --black5: ${m.bg-active};

          /* Base Surfaces (Opaque Modus Vivendi Tinted) */
          --bg_window: ${m.bg-main};
          --bg_base: ${m.bg-dim};
          --bg_preview: ${m.bg-main};

          /* Modus keeps selected fills dark indigo so white text stays crisp,
             and reserves bright #b6a0ff (accent) for focus rings and highlights. */
          --primary: ${m.selected};
          --primary_light: ${m.hover};
          --primary_lighter: ${m.accent};
          --primary_dark: ${m.bg-blue-subtle};
          --primary_darker: ${m.bg-main};

          --text: ${m.fg-main};
          --text_light: ${m.fg-main};
          --text_muted: ${m.fg-dim};
          --text_disabled: ${m.fg-dim};
          --text_inactive: ${m.fg-alt};

          --highlight_color: ${m.accent};

          /* Scrollbar */
          --scrollbar_size: 10px;
          --scrollbar_bg: ${m.bg-main};
          --scrollbar_handle: ${m.bg-inactive};
          --scrollbar_hover: ${m.bg-active};
          --scrollbar_down: ${m.accent};
          --scrollbar_border: ${m.border};

          /* Inputs / Controls */
          --border_color: ${m.bg-inactive};

          --input_bg: ${m.bg-dim};
          --input_bg_hover: ${m.bg-main};
          --input_bg_focus: ${m.bg-main};

          --list_item_bg_selected: ${m.selected};
          --list_item_bg_hover: ${m.hover};

          --input_border: ${m.bg-inactive};
          --input_border_hover: ${m.border};
          --input_border_focus: ${m.accent};

          --button_bg: ${m.bg-inactive};
          --button_bg_hover: ${m.hover};
          --button_bg_down: ${m.selected};
          --button_bg_disabled: ${m.bg-dim};

          --button_bg_red: ${m.bg-red-intense};
          --button_bg_red_hover: #b82525;
          --button_bg_red_down: ${m.bg-red-nuanced};

          --button_border: ${m.bg-active};
          --button_border_hover: ${m.border};
          --button_border_focus: ${m.accent};

          --tab_bg: ${m.bg-dim};
          --tab_bg_hover: ${m.hover};
          --tab_bg_down: ${m.selected};
          --tab_bg_disabled: ${m.bg-main};

          --tab_border: ${m.bg-inactive};
          --tab_border_hover: ${m.border};
          --tab_border_focus: ${m.accent};
          --tab_border_selected: ${m.accent};

          --toolbutton_bg: ${m.bg-dim};
          --toolbutton_bg_hover: ${m.hover};
          --toolbutton_bg_down: ${m.selected};
          --toolbutton_bg_disabled: ${m.bg-main};

          /* Qt Palette */
          --palette_window: ${m.bg-main};
          --palette_windowText: ${m.fg-main};
          --palette_base: ${m.bg-dim};
          --palette_light: ${m.bg-active};
          --palette_mid: ${m.bg-inactive};
          --palette_dark: ${m.bg-main};
          --palette_highlight: ${m.selected};
          --palette_highlightedText: ${m.fg-main};
          --palette_text: ${m.fg-main};
          --palette_link: ${m.accent};
          --palette_linkVisited: ${m.accent3};
          --palette_button: ${m.bg-inactive};
          --palette_buttonText: ${m.fg-main};
          --palette_text_active: ${m.fg-main};
          --palette_text_disabled: ${m.fg-dim};
          --palette_text_inactive: ${m.fg-alt};
      }

      /* --------------------- */
      /* Modus Polish Overrides */

      /* Text selection inside inputs uses Modus's neutral grey region. */
      QLineEdit,
      QTextEdit,
      QPlainTextEdit,
      QAbstractSpinBox,
      QComboBox {
          selection-background-color: ${m.bg-region};
          selection-color: ${m.fg-main};
      }

      QComboBox,
      QDateTimeEdit,
      QLineEdit,
      QTextEdit,
      QPlainTextEdit,
      QSpinBox,
      QDoubleSpinBox {
          border: 1px solid var(--input_border);
      }

      QComboBox::drop-down,
      QDateTimeEdit::drop-down,
      QSpinBox::up-button,
      QDoubleSpinBox::up-button,
      QSpinBox::down-button,
      QDoubleSpinBox::down-button {
          border-color: var(--border_color);
      }

      /* Docks & Hairline Dividers */
      QDockWidget::title {
          background-color: ${m.bg-dim};
          color: ${m.fg-alt};
          border: 1px solid ${m.bg-inactive};
          padding: var(--padding_large) var(--padding_xlarge);
      }

      OBSDock > QWidget {
          background: ${m.bg-dim};
          border: 1px solid ${m.bg-inactive};
          border-top: none;
      }

      OBSDock QToolBar {
          border-top: 1px solid ${m.bg-inactive};
      }

      OBSDock QToolBar QToolButton:hover {
          background-color: ${m.hover};
          border-color: ${m.border};
      }

      QDockWidget::close-button:hover,
      QDockWidget::float-button:hover {
          background: ${m.hover};
      }

      /* Menus, Tooltips, and Item Lists (Modus teal-grey hover, indigo selection) */
      QMenu,
      QMenu > QMenu {
          background-color: ${m.bg-dim};
          border: 1px solid ${m.bg-inactive};
      }

      QToolTip {
          background-color: ${m.bg-dim};
          color: ${m.fg-main};
          border: 1px solid ${m.border};
          padding: 4px 6px;
      }

      QMenuBar::item:selected {
          background: ${m.selected};
          color: ${m.fg-main};
      }

      QMenu::item:hover,
      QListView::item:hover,
      QListWidget::item:hover,
      QComboBox QAbstractItemView::item:hover {
          background: ${m.hover};
          border: 1px solid ${m.border};
          color: ${m.fg-main};
      }

      QMenu::item:selected,
      QMenu > QWidget:selected,
      QListView::item:selected,
      QListWidget::item:selected,
      QComboBox QAbstractItemView::item:selected {
          background-color: ${m.selected};
          border-color: ${m.accent};
          color: ${m.fg-main};
      }

      QMenu::item:selected:hover,
      QListView::item:selected:hover,
      QListWidget::item:selected:hover {
          background: ${m.hover};
          border: 1px solid ${m.accent};
          color: ${m.fg-main};
      }

      QMenu::item:focus,
      QListView::item:focus,
      QListWidget::item:focus,
      QMenu::item:selected:focus,
      QListView::item:selected:focus,
      QListWidget::item:selected:focus {
          border: 1px solid ${m.accent};
      }

      /* Tabs */
      QTabWidget::pane {
          border: 1px solid ${m.bg-inactive};
      }

      QTabBar::tab {
          background: ${m.bg-dim};
          color: ${m.fg-dim};
          border: 1px solid ${m.bg-inactive};
      }

      QTabBar::tab:hover {
          background: ${m.hover};
          color: ${m.fg-main};
          border-color: ${m.border};
      }

      QTabBar::tab:selected {
          background: ${m.selected};
          color: ${m.fg-main};
          border: 1px solid ${m.accent};
      }

      /* Buttons & Active Controls */
      QPushButton {
          background-color: var(--button_bg);
          border: 1px solid var(--button_border);
      }

      QPushButton:hover {
          background-color: var(--button_bg_hover);
          border-color: var(--button_border_hover);
      }

      QPushButton:focus {
          border-color: var(--button_border_focus);
      }

      QPushButton:checked,
      QToolButton:checked,
      .btn-tool:checked {
          background-color: ${m.selected};
          border-color: ${m.accent};
      }

      QPushButton:checked:hover,
      QToolButton:checked:hover,
      .btn-tool:checked:hover {
          background-color: ${m.hover};
          border-color: ${m.accent};
      }

      QPushButton:pressed,
      QPushButton:pressed:hover,
      QToolButton:pressed,
      QToolButton:pressed:hover,
      .btn-tool:pressed,
      .btn-tool:pressed:hover {
          background-color: ${m.selected};
          border-color: ${m.accent};
      }

      .button-primary {
          background-color: ${m.selected};
          border-color: ${m.accent};
      }

      .button-primary:hover,
      .button-primary:focus {
          background-color: ${m.hover};
          border-color: ${m.accent};
      }

      QToolButton,
      QPushButton[toolButton="true"] {
          background-color: var(--toolbutton_bg);
          border-color: ${m.bg-inactive};
      }

      QToolButton:hover,
      QToolButton:focus,
      QPushButton[toolButton="true"]:hover,
      QPushButton[toolButton="true"]:focus {
          background-color: var(--toolbutton_bg_hover);
          border-color: ${m.border};
      }

      /* Active Streaming / Recording / VirtualCam Control States */
      #streamButton:!hover:!pressed.state-active,
      #recordButton:!hover:!pressed.state-active,
      #pauseRecordButton:!hover:!pressed.state-active,
      #replayBufferButton:!hover:!pressed.state-active,
      #virtualCamButton:!hover:!pressed.state-active,
      #modeSwitch:!hover:!pressed.state-active,
      #broadcastButton:!hover:!pressed.state-active {
          background: var(--button_bg_red);
          border-color: ${m.red};
          color: ${m.fg-main};
      }

      #streamButton:hover:!pressed.state-active,
      #recordButton:hover:!pressed.state-active,
      #pauseRecordButton:hover:!pressed.state-active,
      #replayBufferButton:hover:!pressed.state-active,
      #virtualCamButton:hover:!pressed.state-active,
      #modeSwitch:hover:!pressed.state-active,
      #broadcastButton:hover:!pressed.state-active {
          background: var(--button_bg_red_hover);
          border-color: ${m.red-cooler};
          color: ${m.fg-main};
      }

      #streamButton:pressed.state-active,
      #recordButton:pressed.state-active,
      #pauseRecordButton:pressed.state-active,
      #replayBufferButton:pressed.state-active,
      #virtualCamButton:pressed.state-active,
      #modeSwitch:pressed.state-active,
      #broadcastButton:pressed.state-active {
          background: var(--button_bg_red_down);
          border-color: ${m.red};
          color: ${m.fg-main};
      }

      /* Scrollbars */
      QScrollBar {
          background-color: ${m.bg-main};
          border: 1px solid ${m.bg-inactive};
      }

      QScrollBar::handle {
          background-color: ${m.bg-inactive};
          border: 1px solid ${m.bg-active};
      }

      QScrollBar::handle:hover {
          background-color: ${m.bg-active};
          border-color: ${m.border};
      }

      QScrollBar::handle:pressed {
          background-color: ${m.accent};
          border-color: ${m.accent};
      }

      /* Sliders & Audio Mixer */
      QSlider::groove {
          background-color: ${m.bg-inactive};
      }

      QSlider::sub-page:horizontal,
      QSlider::add-page:vertical,
      .slider-tbar::sub-page:horizontal {
          background-color: ${m.accent};
      }

      QSlider::handle {
          background-color: ${m.fg-main};
          border: 1px solid ${m.accent};
      }

      QSlider::handle:hover {
          background-color: ${m.fg-alt};
          border-color: ${m.accent};
      }

      #hVolumeWidgets VolumeControl QSlider::groove:horizontal,
      #vVolumeWidgets VolumeControl QSlider::groove:vertical {
          background: ${m.bg-main};
      }

      VolumeMeter {
          qproperty-backgroundNominalColor: var(--green5);
          qproperty-backgroundWarningColor: var(--yellow5);
          qproperty-backgroundErrorColor: var(--red5);
          qproperty-foregroundNominalColor: ${m.green};
          qproperty-foregroundWarningColor: ${m.yellow};
          qproperty-foregroundErrorColor: ${m.red};
          qproperty-magnitudeColor: ${m.bg-main};
          qproperty-majorTickColor: ${m.fg-alt};
          qproperty-minorTickColor: ${m.border};

          qproperty-backgroundNominalColorDisabled: ${m.bg-inactive};
          qproperty-backgroundWarningColorDisabled: ${m.bg-active};
          qproperty-backgroundErrorColorDisabled: ${m.bg-dim};
          qproperty-foregroundNominalColorDisabled: ${m.fg-dim};
          qproperty-foregroundWarningColorDisabled: ${m.fg-dim};
          qproperty-foregroundErrorColorDisabled: ${m.fg-main};
      }

      /* Status Bar, Headers, Progress & Preview Frame */
      OBSBasicStatusBar {
          background: ${m.bg-dim};
          border-top: 1px solid ${m.bg-inactive};
      }

      QHeaderView::section {
          background-color: ${m.bg-dim};
          color: ${m.fg-alt};
          border-left: 1px solid ${m.bg-inactive};
          border-right: 1px solid ${m.bg-inactive};
          border-bottom: 1px solid ${m.bg-inactive};
      }

      QProgressBar::chunk {
          background: ${m.accent};
          border-top: 1px solid ${m.fg-alt};
          border-bottom: 2px solid ${m.selected};
      }

      #previewXContainer,
      #previewScalingMode,
      #previewXScrollBar,
      #previewYScrollBar {
          border: 1px solid ${m.bg-inactive};
      }
    '';
  in {
    xdg.configFile."obs-studio/themes/ModusVivendiTinted.ovt".text = theme;

    # OBS 33 stores [Appearance] Theme=<id> in user.ini (not global.ini).
    # Preserve all existing INI keys, seed the theme ID in user.ini, and remove
    # any legacy ModusVivendiTinted.qss file or global.ini Theme= entry.
    home.activation.obsTheme = lib.hm.dag.entryAfter ["writeBoundary"] ''
      obsDir=${lib.escapeShellArg "${config.xdg.configHome}/obs-studio"}
      userIni="$obsDir/user.ini"
      globalIni="$obsDir/global.ini"
      themeId="com.obsproject.Yami.ModusVivendiTinted"
      if [ -z "''${DRY_RUN_CMD:-}" ]; then
        ${pkgs.coreutils}/bin/rm -f "$obsDir/themes/ModusVivendiTinted.qss"
        ${pkgs.coreutils}/bin/mkdir -p "$obsDir"
        if [ ! -e "$userIni" ]; then
          printf '[Appearance]\nTheme=%s\n' "$themeId" > "$userIni"
        else
          tmp="$(${pkgs.coreutils}/bin/mktemp)"
          ${pkgs.gawk}/bin/awk -v theme="$themeId" '
            BEGIN { in_app = 0; seen_app = 0; set_theme = 0 }
            /^\[.*\]/ {
              if (in_app && !set_theme) {
                print "Theme=" theme
                set_theme = 1
              }
              in_app = ($0 ~ /^\[Appearance\][[:space:]]*$/)
              if (in_app) seen_app = 1
              print
              next
            }
            in_app && /^Theme=/ {
              if (!set_theme) {
                print "Theme=" theme
                set_theme = 1
              }
              next
            }
            { print }
            END {
              if (in_app && !set_theme) {
                print "Theme=" theme
              } else if (!seen_app) {
                print ""
                print "[Appearance]"
                print "Theme=" theme
              }
            }
          ' "$userIni" > "$tmp" && ${pkgs.coreutils}/bin/mv "$tmp" "$userIni"
        fi
        if [ -e "$globalIni" ] && ${pkgs.gnugrep}/bin/grep -q '^Theme=ModusVivendiTinted$' "$globalIni"; then
          ${pkgs.gnused}/bin/sed -i '/^Theme=ModusVivendiTinted$/d' "$globalIni"
        fi
      fi
    '';
  };
}
