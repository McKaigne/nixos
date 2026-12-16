{inputs, ...}: {
  flake.modules.homeManager.spicetify = {pkgs, ...}: let
    m = import ../../appearance/_modus.nix;
    spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
    # Hazy, served from the store rather than its CDN: the playing song's
    # cover, blurred, behind translucent panels.
    hazy = pkgs.runCommand "spicetify-hazy" {} ''
      cp -r ${spicePkgs.themes.hazy.src} $out
      chmod -R u+w $out
      cp $out/app.css $out/user.css
    '';
  in {
    imports = [inputs.spicetify-nix.homeManagerModules.spicetify];

    # Spotify in Hazy with Modus Vivendi colours: white text, grey menus and
    # highlights, the desktop's main accent for playback and active links,
    # red only for hearts and errors.
    programs.spicetify = {
      enable = true;
      theme =
        spicePkgs.themes.hazy
        // {
          src = hazy;
          injectThemeJs = false;
          # Hazy tints the accent from each cover; keep the desktop's.
          additionalCss = ''
            :root {
              --spice-button: ${m.accent} !important;
              --spice-button-active: ${m.accent} !important;
              --spice-accent: ${m.accent} !important;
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
        button = m.fg-main;
        button-active = m.fg-dim;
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
