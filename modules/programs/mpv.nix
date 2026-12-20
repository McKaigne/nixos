{
  flake.modules.homeManager."mpv" = let
    m = import ../appearance/_modus.nix;
    style = import ../appearance/_style.nix;
  in {
    programs.mpv = {
      enable = true;

      # Opaque Modus canvas (#0d0e1c) keeps video colors accurate while matching
      # the desktop palette for OSD, subtitles, and the built-in OSC.
      config = {
        background-color = m.bg-main;
        osd-font = style.sansFont;
        osd-font-size = 32;
        osd-color = m.fg-main;
        osd-border-color = m.bg-main;
        osd-back-color = "#d9${m.bare m.bg-dim}";
        osd-selected-color = m.accent;
        osd-selected-outline-color = m.bg-main;
        osd-bar-align-y = "0.85";
        sub-font = style.sansFont;
        sub-color = m.fg-main;
        sub-border-color = m.bg-main;
      };

      # Built-in osc.lua (mpv 0.42) expects 6-digit #RRGGBB hex colors; boxalpha
      # controls panel transparency (0 opaque .. 255 transparent).
      scriptOpts.osc = {
        layout = "bottombar";
        boxalpha = 50;
        timetotal = true;
        hidetimeout = 1000;
        background_color = m.bg-dim;
        title_color = m.fg-main;
        timecode_color = m.fg-alt;
        time_pos_color = m.fg-main;
        time_pos_outline_color = m.bg-main;
        buttons_color = m.fg-main;
        small_buttonsL_color = m.fg-alt;
        small_buttonsR_color = m.fg-alt;
        top_buttons_color = m.fg-alt;
        held_element_color = m.accent;
      };
    };
  };
}
