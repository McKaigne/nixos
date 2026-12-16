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
        hide_when_typing = false;
        hide_timeout_ms = 30000;
      };

      focus.follows_mouse = "sloppy";
    };
  };
}
