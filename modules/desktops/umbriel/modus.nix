{
  # Modus Vivendi for Umbriel's borders, tab and title bars and overview, in
  # its own file that the main config includes (last, so it wins).
  flake.modules.homeManager."desktop-umbriel" = {pkgs, ...}: let
    m = import ../../appearance/_modus.nix;
    c = color: alpha: "${color}${alpha}";
    solid = color: c color "FF";
  in {
    xdg.configFile."umbriel/modus.toml".source = (pkgs.formats.toml {}).generate "umbriel-modus.toml" {
      colors = {
        background = solid m.bg-dim;
        text_primary = solid m.fg-main;
        text_muted = solid m.fg-dim;
        accent_primary = solid m.accent;
        accent_secondary = solid m.accent2;
        warning = solid m.yellow-warmer;
        error = solid m.red;
        # Match Modus Vivendi Tinted glass instead of bright magenta when dragging windows.
        insert_hint = c m.bg-main "99";
        backdrop = solid m.bg-inactive;
        border = {
          focused = solid m.accent;
          unfocused = solid m.bg-inactive;
          outer = solid m.bg-main;
        };
        overview = {
          background_tint = c m.bg-main "88";
          badge = solid m.accent;
          workspace_background = solid m.bg-main;
        };
        tab_bar = {
          background = solid m.bg-dim;
          text = solid m.fg-dim;
          active = solid m.selected;
          active_text = solid m.on-selected;
          active_unfocused = solid m.bg-inactive;
          active_unfocused_text = solid m.fg-main;
          urgent = solid m.red;
          urgent_text = solid m.on-accent;
        };
        title_bar = {
          background = solid m.bg-dim;
          background_unfocused = solid m.bg-main;
          text = solid m.fg-main;
          text_unfocused = solid m.fg-dim;
          close = solid m.red;
          close_glyph = solid m.on-accent;
          close_glyph_hover = solid m.on-accent;
          maximize = solid m.accent;
          maximize_glyph = solid m.on-accent;
          maximize_glyph_hover = solid m.on-accent;
          minimize = solid m.accent2;
          minimize_glyph = solid m.on-accent;
          minimize_glyph_hover = solid m.on-accent;
        };
      };
      window_rule = [
        {
          match.is_scratchpad = true;
          border_color_focused = solid m.accent3;
          border_color_unfocused = solid m.bg-hover;
        }
      ];
    };

    programs.umbriel.settings.include.optional.files = [
      "modus.toml"
    ];
  };
}
