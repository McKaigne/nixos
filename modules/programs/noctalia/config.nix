let
  style = import ../../appearance/_style.nix;
  wallpaperDir = "/var/lib/wallpapers";
in {
  modules.homeManager."noctalia" = {
    config,
    lib,
    pkgs,
    ...
  }: let
    w = config.workstation.screenWidth;
    primaryOutput = config.workstation.primaryOutput;
    # Float the bar at the width of a lone centered window (486px margin at
    # 1920 wide with style.gap = 8).
    barMargin = (style.barGeometry w).paneMargin;
    # The desktop widget layout below was made on a 2560x1440 screen, and
    # Noctalia keeps positions and sizes in pixels. Scale it to this machine.
    scale =
      if w == null
      then 1.0
      else w / 2560.0;
    rescale = widgets:
      lib.mapAttrs (_: widget:
        widget
        // {
          cx = widget.cx * scale;
          cy = widget.cy * scale;
          box_width = widget.box_width * scale;
          box_height = widget.box_height * scale;
          placement_width = 2560.0 * scale;
          placement_height = 1440.0 * scale;
        })
      widgets;
    # Hide session power buttons, media/controls, and password reveal on the
    # lockscreen across both hyde (DP-1) and castor (eDP-1).
    loginBox = output: {
      box_height = 196.0;
      box_width = 810.0;
      cx = 960.0;
      cy = 898.0;
      inherit output;
      placement_height = 1080.0;
      placement_width = 1920.0;
      rotation = 0.0;
      type = "login_box";
      settings = {
        background_color = "surface_container";
        background_opacity = 0.88;
        background_radius = 12.0;
        center_password_text = false;
        input_opacity = 1.0;
        input_radius = 6.0;
        layout = "regular";
        show_caps_lock = true;
        show_keyboard_layout = true;
        show_login_button = true;
        show_media = false;
        show_media_controls = false;
        show_password_reveal = false;
        show_session_buttons = false;
        show_unlock_hint = true;
        show_weather = true;
      };
    };
    loginBoxId = "lockscreen-login-box@${primaryOutput}";
  in {
    xdg.configFile."noctalia/10-config.toml".source = (pkgs.formats.toml {}).generate "10-config.toml" {
      accessibility = {
        ui_scale = 1.15;
        font_scale = 1.05;
      };

      audio = {
        enable_sounds = true;
        sound_theme = "Smooth";
        sound_volume = 0.35;
      };

      backdrop = {
        blur_intensity = 0.3;
        tint_intensity = 0.0;
      };

      bar = {
        order = [
          "fancy"
        ];
        fancy = {
          # System gauges and what's playing on the left, workspaces in the
          # middle, tray, controls and the time on the right.
          start = [
            "cpu"
            "ram"
            "temp"
            "gap"
            "media"
          ];
          center = [
            "workspaces"
          ];
          end = [
            "tray_2"
            "network"
            "volume"
            "input_volume"
            "brightness"
            "battery"
            "clock"
            "session"
          ];
          hover_highlight = false;
          # Float the bar at the width of a lone centered window, with the
          # same corners and translucency.
          margin_ends = barMargin;
          margin_edge = style.gap;
          concave_edge_corners = false;
          radius = style.radius;
          background_opacity = style.opacity;
          compositor_blur = true;
          # Match accessibility.ui_scale (1.15) and ~17px code/panel text cleanly.
          scale = 1.15;
          thickness = 38;
          padding = 18;
          widget_spacing = 10;
        };
      };

      brightness = {
        enable_ddcutil = true;
      };

      control_center = {
        hidden_tabs = [
          "power"
          "network"
        ];
        show_shortcut_labels = false;
        width = 750;
        shortcuts = [
          {type = "notification";}
          {type = "clipboard";}
          {type = "nightlight";}
          {type = "wallpaper";}
        ];
      };

      desktop_widgets = {
        enabled = true;
        schema_version = 2;
        # The only widget list: a widget_order saved in local settings.toml by the
        # widget editor would override it.
        widget_order = [
          "desktop-widget-0000000000000001"
        ];
        grid = {
          cell_size = 16;
          major_interval = 4;
          visible = true;
        };
        # Audio bars along the bottom edge of the screen, full width, mirrored
        # with the bass at both corners. Its colour is a theme role and it has
        # no background. Bar and gap widths round down to whole pixels and the
        # rest becomes side margin, so 64 bands (10px bars, 5px gaps) fill a
        # 1920px screen to within 5px.
        widget = rescale {
          "desktop-widget-0000000000000001" = {
            box_height = 240.0;
            box_width = 2560.0;
            cx = 1280.0;
            cy = 1320.0;
            output = primaryOutput;
            rotation = 0.0;
            type = "audio_visualizer";
            settings = {
              background = false;
              bands = 64;
              mirrored = true;
              reversed = true;
              centered = false;
              show_when_idle = false;
              color_1 = "primary";
              color_2 = "primary";
            };
          };
        };
      };

      dock = {
        enabled = false;
        colorize_icons = true;
        concave_edge_corners = true;
        icon_size = 26;
        launcher_position = "start";
        pinned = [
          "foot"
          "pcmanfm"
        ];
        radius = 12;
        reserve_space = false;
        shadow = false;
      };

      hot_corners = {
        delay_ms = 2000;
        enabled = false;
      };

      idle = {
        behavior_order = [
          "lock"
          "screen-off"
          "lock-and-suspend"
        ];
        behavior = {
          lock = {
            action = "lock";
            enabled = false;
            timeout = 5.0;
          };
          lock-and-suspend = {
            action = "lock_and_suspend";
            enabled = false;
            timeout = 5.0;
          };
          screen-off = {
            action = "screen_off";
            enabled = false;
            timeout = 10.0;
          };
        };
      };

      keybinds = {
        tab_previous = [
          "Shift+ISO_Left_Tab"
        ];
        validate = [
          "Return"
          "KP_Enter"
        ];
      };

      location = {
        auto_locate = false;
      };

      lockscreen = {
        blur_intensity = 0.0;
        fingerprint = false;
        # Lid close and every other suspend lock first (Noctalia's default,
        # pinned: idle never locks, so this is castor's only auto-lock).
        lock_before_suspend = true;
        tint_intensity = 0.0;
        transition = [
          "stripes"
        ];
      };

      lockscreen_widgets = {
        enabled = false;
        schema_version = 2;
        widget_order = [
          loginBoxId
        ];
        grid = {
          cell_size = 16;
          major_interval = 4;
          visible = true;
        };
        widget = {
          ${loginBoxId} = loginBox primaryOutput;
        };
      };

      nightlight = {
        temperature_night = 3600;
      };

      notification = {
        background_opacity = style.opacity;
        filter_order = [];
        history_retention_hours = 1;
      };

      osd = {
        background_opacity = style.opacity;
        orientation = "vertical";
        position_vertical = "center_right";
        kinds = {
          keyboard_backlight = false;
          keyboard_layout = false;
          lock_keys = false;
          media = false;
          privacy = false;
        };
      };

      plugins = {
        # No automatic remote plugin fetches or updates; explicit empty source
        # overrides Noctalia's default community git catalog.
        auto_update = "none";
        # Mod+/ uses Umbriel's built-in cheatsheet.
        enabled = [];
        source = [];
      };

      shell = {
        app_icon_color = "on_surface";
        avatar_path = "${../../../assets/avatar.jpg}";
        button_borders = false;
        card_borders = false;
        circular_avatar = false;
        font_family = style.sansFont;
        input_borders = false;
        launch_apps_as_systemd_services = true;
        polkit_agent = true;
        popup_borders = false;
        screen_time_enabled = true;
        settings_show_advanced = true;
        show_location = false;
        telemetry_enabled = false;
        # Glass settings window over Umbriel's blur (Noctalia fixes it at 80%).
        settings_window_translucent = true;
        umbriel_overview_type_to_launch_enabled = true;
        greeter_sync = {
          auto_sync = true;
        };
        launcher = {
          compact = true;
          pinned = [];
          show_app_actions = true;
          width = 670;
        };
        panel = {
          # Floating panels at 55% (glass; soft would be 80%), the nearest
          # Noctalia offers to the bar, terminals and GTK apps' 60%
          # (appearance/_style.nix opacity).
          transparency_mode = "glass";
          borders = false;
          # Every panel floats free of the bar.
          clipboard_placement = "floating";
          control_center_placement = "floating";
          launcher_placement = "floating";
          polkit_placement = "floating";
          session_placement = "floating";
          wallpaper_placement = "floating";
          list_item_background = true;
          open_near_click_session = true;
          shadow = false;
        };
        screen_corners = {
          size = 1;
        };
        screenshot = {
          confirm_region = true;
          pipe_to_command = false;
          save_to_file = false;
          show_cursor = true;
          copy_to_clipboard = true;
          skip_annotate_on_copy_save = false;
        };
        session = {
          grid = true;
          grid_columns = 1;
          actions = [
            {
              action = "lock";
              countdown_seconds = 0.0;
              enabled = true;
              shortcut = "1";
              variant = "default";
            }
            {
              action = "logout";
              countdown_seconds = 0.0;
              enabled = true;
              shortcut = "2";
              variant = "default";
            }
            {
              action = "suspend";
              countdown_seconds = 0.0;
              enabled = true;
              variant = "default";
            }
            {
              action = "lock_and_suspend";
              countdown_seconds = 0.0;
              enabled = true;
              shortcut = "3";
              variant = "default";
            }
            {
              action = "reboot";
              countdown_seconds = 0.0;
              enabled = true;
              shortcut = "4";
              variant = "default";
            }
            {
              action = "shutdown";
              countdown_seconds = 10.0;
              enabled = true;
              shortcut = "5";
              variant = "destructive";
            }
          ];
        };
        shadow = {
          alpha = 0.0;
        };
        window_switcher = {
          colorize_icons = true;
          mru = true;
          show_count = false;
        };
        clipboard_enabled = true;
      };

      system = {
        monitor = {
          cpu_temp_activity_threshold = 70;
        };
      };

      # Modus Vivendi Tinted, from appearance/_modus.nix (see default.nix). Every app
      # gets its colors from that file in its own module, so Noctalia renders
      # no app templates: the shell is the only thing it colors.
      theme = {
        mode = "dark";
        source = "custom";
        custom_palette = "modus-vivendi-tinted";
        templates = {
          # Disable builtin/community templates so Noctalia neither writes app
          # files nor fetches the remote catalog from api.noctalia.dev.
          enable_builtin_templates = false;
          builtin_ids = [];
          enable_community_templates = false;
          community_ids = [];
        };
      };

      wallpaper = {
        directory = wallpaperDir;
        transition = [
          "melt"
        ];
        default = {
          path = "${wallpaperDir}/isekaiJoucho.jpg";
        };
      };

      widget = {
        active_window = {
          colorize_icons = true;
          max_length = 220;
          title_scroll = "on_hover";
        };
        battery = {
          display_mode = "graphic";
          scale = 0.65;
          show_label = false;
        };
        brightness = {
          glyph_position = "after";
          peek = true;
          peek_delay_ms = 350;
        };
        clock = {
          anchor = true;
          format = "{:%H:%M}";
          tooltip_format = "{:%A, %B %d, %Y}";
        };
        # CPU, RAM and temperature as bare gauges.
        cpu = {
          show_value = false;
          visualization = "gauge";
        };
        gap = {
          type = "spacer";
          length = 14;
        };
        input_volume = {
          glyph_position = "after";
          peek = true;
          peek_delay_ms = 350;
        };
        launcher = {
          custom_image = "${../../../assets/icons/nix-lavender.png}";
          custom_image_colorize = true;
        };
        launcher_2 = {
          type = "launcher";
        };
        media = {
          show_glyph = false;
          hide_when_no_media = true;
          max_length = 240;
          title_scroll = "on_hover";
        };
        network = {
          glyph_position = "after";
          peek = true;
          peek_delay_ms = 350;
          show_label = true;
        };
        network_rx = {
          network_speed_compact = true;
          show_value = true;
          visualization = "none";
        };
        network_tx = {
          network_speed_compact = true;
          show_value = true;
          visualization = "none";
        };
        notifications = {
          hide_when_no_unread = true;
        };
        ram = {
          show_value = false;
          visualization = "gauge";
        };
        taskbar = {
          colorize_icons = true;
          group_single_icon_per_app = true;
          hide_empty_workspaces = true;
          pinned = [
            "pcmanfm"
          ];
          workspace_label_placement = "inside";
        };
        temp = {
          show_value = false;
          visualization = "gauge";
        };
        tray = {
          colorize_icons = true;
          glyph_position = "after";
          peek = true;
          peek_delay_ms = 350;
        };
        tray_2 = {
          colorize_icons = true;
          detached_panel = true;
          drawer = true;
          type = "tray";
        };
        volume = {
          glyph_position = "after";
          peek = true;
          peek_delay_ms = 350;
        };
        wallpaper = {
          actions = {
            right = "wallpaper-random";
          };
        };
        weather = {
          show_condition = false;
        };
        # Small unlabeled pills: the current one in the accent colour,
        # occupied ones in the text colour, empty ones faded.
        workspaces = {
          style = "regular";
          pill_scale = 0.5;
          show_labels = false;
          focused_color = "primary";
          occupied_color = "on_surface";
          empty_color = "outline_variant";
          anchor = true;
        };
      };
    };
  };
}
