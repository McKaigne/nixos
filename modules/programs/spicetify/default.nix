{inputs, ...}: {
  flake.modules.homeManager.spicetify = {pkgs, ...}: let
    m = import ../../appearance/_modus.nix;
    spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  in {
    imports = [inputs.spicetify-nix.homeManagerModules.spicetify];

    # Spotify in Modus Vivendi Tinted flat #0d0e1c + Umbriel crisp-glass:
    # Spotify CEF Views is opaque, so removing cover-tinted gradients and
    # dynamic backgrounds lets Umbriel's 0.60 frosted glass match foot cleanly.
    programs.spicetify = {
      enable = true;
      theme =
        spicePkgs.themes.default
        // {
          additionalCss = ''
            :root {
              --spice-button: ${m.accent} !important;
              --spice-button-active: ${m.accent} !important;
              --spice-accent: ${m.accent} !important;
              --extracted-entity-color: var(--spice-main) !important;
              --background-noise: none !important;
              --lyrics-color-background: var(--spice-main) !important;
            }

            html,
            body,
            .Root,
            .Root__top-container,
            .Root__main-view,
            .Root__nav-bar,
            .Root__now-playing-bar,
            .Root__globalNav,
            .Root__right-sidebar-peek,
            .main-yourLibraryX-entryPoints,
            .main-home-homeHeader,
            .main-entityHeader-backgroundColor,
            .main-entityHeader-overlay,
            .main-actionBarBackground-background,
            .playlist-playlist-actionBarBackground-background,
            .main-topBar-background,
            .main-topBar-overlay,
            .lyrics-lyrics-background {
              background-color: var(--spice-main) !important;
              background-image: none !important;
            }

            .main-nowPlayingView-mainWrapper {
              background: var(--spice-main) !important;
            }

            .main-nowPlayingView-contextItemInfo::before,
            .main-nowPlayingView-canvasVisualEnhancement::before,
            .main-nowPlayingView-canvasVisualEnhancement::after {
              background: none !important;
            }

            .encore-dark-theme,
            .encore-base-set,
            .encore-app-frame-set,
            .encore-muted-accent-set,
            .encore-inverted-dark-set {
              --background-base: ${m.bg-main} !important;
              --background-highlight: ${m.bg-dim} !important;
              --background-press: ${m.bg-inactive} !important;
              --background-elevated-base: ${m.bg-dim} !important;
              --background-elevated-highlight: ${m.bg-inactive} !important;
              --background-elevated-press: ${m.bg-active} !important;
              --background-tinted-base: ${m.bg-dim} !important;
              --background-tinted-highlight: ${m.bg-inactive} !important;
              --background-tinted-press: ${m.bg-active} !important;
              --text-base: ${m.fg-main} !important;
              --text-subdued: ${m.fg-dim} !important;
              --text-bright-accent: ${m.accent} !important;
              --essential-base: ${m.fg-main} !important;
              --essential-subdued: ${m.border} !important;
              --essential-bright-accent: ${m.accent} !important;
              --decorative-base: ${m.fg-main} !important;
              --decorative-subdued: ${m.border} !important;
            }

            .encore-bright-accent-set {
              --background-base: ${m.accent} !important;
              --background-highlight: ${m.accent} !important;
              --background-press: ${m.accent} !important;
              --background-elevated-base: ${m.accent} !important;
              --background-elevated-highlight: ${m.accent} !important;
              --background-elevated-press: ${m.accent} !important;
              --text-base: ${m.on-accent} !important;
              --text-subdued: ${m.on-accent} !important;
              --essential-base: ${m.on-accent} !important;
              --decorative-subdued: ${m.accent} !important;
            }
          '';
        };
      customColorScheme = builtins.mapAttrs (_: m.bare) {
        text = m.fg-main;
        subtext = m.fg-dim;
        main = m.bg-main;
        main-elevated = m.bg-dim;
        main-transition = m.bg-main;
        highlight = m.bg-inactive;
        highlight-elevated = m.bg-active;
        sidebar = m.bg-main;
        player = m.bg-main;
        card = m.bg-main;
        shadow = m.bg-main;
        selected-row = m.fg-main;
        button = m.accent;
        button-active = m.accent;
        button-disabled = m.border;
        tab-active = m.bg-inactive;
        notification = m.bg-active;
        notification-error = m.red;
        misc = m.border;
        play-button = m.accent;
        play-button-active = m.accent;
        progress-fg = m.accent;
        progress-bg = m.bg-active;
        heart = m.red;
        pagelink-active = m.accent;
        radio-btn-active = m.accent;
      };
      enabledExtensions = with spicePkgs.extensions; [
        adblockify
        beautifulLyrics
        fullAppDisplay
        hidePodcasts
        shuffle # shuffle+
      ];
    };
  };
}
