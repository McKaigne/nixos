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
    # Modus Vivendi Tinted for OBS's own widgets.
    theme = ''
      OBSTheme {
        window: ${m.bg-main};
        windowText: ${m.fg-main};
        base: ${m.bg-dim};
        alternateBase: ${m.bg-main};
        text: ${m.fg-main};
        button: ${m.bg-inactive};
        buttonText: ${m.fg-main};
        brightText: ${m.accent3};
        highlight: ${m.selected};
        highlightedText: ${m.on-selected};
      }
      QWidget {
        background-color: ${m.bg-main};
        color: ${m.fg-main};
        selection-background-color: ${m.selected};
        selection-color: ${m.on-selected};
      }
      QDockWidget::title {
        background-color: ${m.bg-dim};
        padding: 4px;
      }
      QToolBar {
        background-color: ${m.bg-dim};
        border: none;
      }
      QStatusBar {
        background-color: ${m.bg-main};
        color: ${m.fg-dim};
      }
      QPushButton {
        background-color: ${m.bg-inactive};
        border: 1px solid ${m.bg-inactive};
        border-radius: 4px;
        padding: 4px 12px;
      }
      QPushButton:hover {
        background-color: ${m.hover};
      }
      QPushButton:pressed {
        background-color: ${m.accent};
        color: ${m.on-accent};
      }
      QLineEdit, QTextEdit, QPlainTextEdit {
        background-color: ${m.bg-dim};
        border: 1px solid ${m.bg-inactive};
        border-radius: 4px;
        color: ${m.fg-main};
      }
      ${import ../../appearance/_qss.nix}
      QScrollBar:vertical {
        background: ${m.bg-dim};
        width: 8px;
      }
      QScrollBar::handle:vertical {
        background: ${m.bg-inactive};
        border-radius: 4px;
      }
    '';
  in {
    xdg.configFile."obs-studio/themes/ModusVivendiTinted.qss".text = theme;

    # OBS rewrites global.ini itself, so select the theme rather than owning it.
    home.activation.obsTheme = lib.hm.dag.entryAfter ["writeBoundary"] ''
      ini=${lib.escapeShellArg "${config.xdg.configHome}/obs-studio/global.ini"}
      if [ -z "''${DRY_RUN_CMD:-}" ]; then
        ${pkgs.coreutils}/bin/mkdir -p "$(dirname "$ini")"
        if [ ! -e "$ini" ]; then
          printf '[Appearance]\nTheme=ModusVivendiTinted\n' > "$ini"
        elif ${pkgs.gnugrep}/bin/grep -q '^Theme=' "$ini"; then
          ${pkgs.gnused}/bin/sed -i 's/^Theme=.*/Theme=ModusVivendiTinted/' "$ini"
        elif ${pkgs.gnugrep}/bin/grep -q '^\[Appearance\]' "$ini"; then
          ${pkgs.gnused}/bin/sed -i '/^\[Appearance\]/a Theme=ModusVivendiTinted' "$ini"
        else
          printf '\n[Appearance]\nTheme=ModusVivendiTinted\n' >> "$ini"
        fi
      fi
    '';
  };
}
