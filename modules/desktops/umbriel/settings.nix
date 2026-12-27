let
  m = import ../../appearance/_modus.nix;
  style = import ../../appearance/_style.nix;
  c = color: alpha: "${color}${alpha}";
  solid = color: c color "FF";
in {
  modules.homeManager."desktop-umbriel" = {
    config,
    pkgs,
    lib,
    ...
  }: let
    noctalia = lib.getExe pkgs.noctalia;
    cursorSize = config.workstation.cursor.size;
    cursorName = config.workstation.cursor.name;
  in {
    programs.umbriel.settings = {
      general = {
        show_cheatsheet = false;
        autostart = [
          noctalia
        ];
      };

      scratchpad = [
        {name = "terminal";}
      ];

      environment = {
        PROTON_ENABLE_WAYLAND = "1";
        DXVK_HDR = "1";
        XCURSOR_THEME = cursorName;
        XCURSOR_SIZE = toString cursorSize;
      };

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

      layout = {
        mode = "scrolling";
        gap = style.gap;
        extent_presets = [
          0.333
          0.5
          0.667
        ];
        scrolling = {
          default_extent_fraction = 0.5;
          # A lone window (or any strip narrower than the screen) sits centered.
          center_underfull_strip = true;
        };
        stacking.drop_zones = true;
      };

      workspaces.back_and_forth = true;

      input = {
        middle_click_paste = true;

        keyboard = {
          layout = "us";
          variant = "";
          repeat_rate = 25;
          repeat_delay = 600;
        };

        touchpad = {
          tap = true;
          natural_scroll = true;
        };

        mouse = {
          accel_profile = "flat";
          sensitivity = 0.4;
          # Umbriel v1.0.0 removed `scroll_wheel_step` in favor of `scroll_factor` (default 1.0).
        };

        cursor = {
          theme = cursorName;
          size = cursorSize;
          hardware_cursor = true;
          # Warp pointer to newly focused windows on keyboard navigation and hide
          # it while typing or after brief idle (shows again on pointer motion).
          follows_focus = true;
          hide_when_typing = true;
          hide_timeout_ms = 2000;
        };

        focus.follows_mouse = "sloppy";
      };

      appearance = {
        prefer_no_csd = true;
        # Borderless: focus shows through dimming, not a frame.
        border_width = 0;
        outer_border_width = 0;
        corner_radius = style.radius;
        title_bar = {
          mode = "off";
        };

        shadow = {
          enabled = false;
          softness = 0;
          offset_x = 5;
          offset_y = 5;
        };

        blur = {
          enabled = true;
          inherit (style.blur) passes radius;
          # Darkened so white text stays readable over the thinner glass,
          # with the wallpaper's color kept up.
          noise = 0.03;
          brightness = 0.8;
          contrast = 0.9;
          saturation = 1.3;
          # One shared blur of the wallpaper: uniform frosted glass everywhere.
          optimized = true;
        };
      };

      hot_corners.bottom_left = {
        enabled = true;
        delay_ms = 500;
        action = "overview-toggle";
      };
    };

    home.sessionVariables = {
      XDG_CURRENT_DESKTOP = "Umbriel";
      XDG_SESSION_TYPE = "wayland";
      XDG_SESSION_DESKTOP = "Umbriel";
    };
  };
}
