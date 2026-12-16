{
  flake.modules.homeManager."noctalia" = {pkgs, ...}: let
    # Hide session power buttons, media/controls, and password reveal on the
    # lockscreen across both hyde (DP-1) and castor (eDP-1). Both IDs must be
    # listed in widget_order because Noctalia drops widgets omitted from it.
    loginBox = output: {
      "box_height" = 196.0;
      "box_width" = 810.0;
      "cx" = 960.0;
      "cy" = 898.0;
      "output" = output;
      "placement_height" = 1080.0;
      "placement_width" = 1920.0;
      "rotation" = 0.0;
      "type" = "login_box";
      "settings" = {
        "background_color" = "surface_container";
        "background_opacity" = 0.88;
        "background_radius" = 12.0;
        "center_password_text" = false;
        "input_opacity" = 1.0;
        "input_radius" = 6.0;
        "layout" = "regular";
        "show_caps_lock" = true;
        "show_keyboard_layout" = true;
        "show_login_button" = true;
        "show_media" = false;
        "show_media_controls" = false;
        "show_password_reveal" = false;
        "show_session_buttons" = false;
        "show_unlock_hint" = true;
        "show_weather" = true;
      };
    };
  in {
    xdg.configFile."noctalia/42-lockscreen-widgets.toml".source = (pkgs.formats.toml {}).generate "42-lockscreen-widgets.toml" {
      "lockscreen_widgets" = {
        "enabled" = false;
        "schema_version" = 2;
        "widget_order" = [
          "lockscreen-login-box@DP-1"
          "lockscreen-login-box@eDP-1"
        ];
        "grid" = {
          "cell_size" = 16;
          "major_interval" = 4;
          "visible" = true;
        };
        "widget" = {
          "lockscreen-login-box@DP-1" = loginBox "DP-1";
          "lockscreen-login-box@eDP-1" = loginBox "eDP-1";
        };
      };
    };
  };
}
