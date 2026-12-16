{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.nixos.zathura = {
    home-manager.sharedModules = [flakeConfig.flake.modules.homeManager.zathura];
  };

  flake.modules.homeManager.zathura = let
    style = import ../../appearance/_style.nix;
    m = import ../../appearance/_modus.nix;
    glass = color: m.rgba color (import ../../appearance/_style.nix).opacity;
    clear = color: m.rgba color 0;
  in {
    programs.zathura = {
      enable = true;
      options = {
        font = "${style.sansFont} ${toString style.uiFontSize}";
        recolor = "true";
        recolor-keephue = "true";
        # Recolored pages take the glass background from the theme; pictures
        # keep their real colors and stay solid.
        recolor-reverse-video = "true";
        selection-clipboard = "clipboard";
        window-title-basename = "true";

        # Modus Vivendi; backgrounds take the shared glass opacity, the bars
        # sit clear on top of it.
        default-bg = glass m.bg-main;
        default-fg = m.fg-main;
        statusbar-bg = clear m.bg-main;
        statusbar-fg = m.fg-main;
        inputbar-bg = clear m.bg-main;
        inputbar-fg = m.fg-main;
        notification-bg = clear m.bg-main;
        notification-fg = m.fg-main;
        notification-error-bg = m.red;
        notification-error-fg = m.on-accent;
        notification-warning-bg = m.yellow-warmer;
        notification-warning-fg = m.on-accent;
        highlight-color = m.bg-region;
        highlight-active-color = m.accent2;
        completion-bg = glass m.bg-dim;
        completion-fg = m.fg-main;
        completion-highlight-bg = m.selected;
        completion-highlight-fg = m.on-selected;
        index-bg = glass m.bg-main;
        index-fg = m.fg-main;
        index-active-bg = m.selected;
        index-active-fg = m.on-selected;
        render-loading-bg = glass m.bg-main;
        render-loading-fg = m.fg-main;
        recolor-lightcolor = clear m.bg-main;
        recolor-darkcolor = m.fg-main;
      };
    };
  };
}
