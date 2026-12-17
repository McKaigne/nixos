{
  flake.modules.homeManager."desktop-umbriel" = {config, ...}: {
    programs.umbriel.settings.input = {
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
        theme = config.workstation.cursor.theme;
        size = 24;
        hardware_cursor = true;
        # Warp pointer to newly focused windows on keyboard navigation and hide
        # it while typing or after brief idle (shows again on pointer motion).
        follows_focus = true;
        hide_when_typing = true;
        hide_timeout_ms = 2000;
      };

      focus.follows_mouse = "sloppy";
    };
  };
}
