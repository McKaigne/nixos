let
  style = import ../../appearance/_style.nix;
in {
  flake.modules.homeManager."desktop-umbriel" = {
    config,
    pkgs,
    lib,
    ...
  }: let
    # Match the floating Noctalia bar width from modules/programs/noctalia/config/bars.nix
    # (on 1920px screens with style.gap = 8: paneMargin = 486, barWidth = 948).
    w = config.workstation.screenWidth;
    paneMargin =
      if w == null
      then 486
      else w / 4 + 3 * style.gap / 4;
    barWidth =
      if w == null
      then 948
      else w - 2 * paneMargin;
    # Unfocused windows recede: darker, and faded by unfocusedOpacity (1.0,
    # no fade, in _style.nix). Samples are premultiplied, so fading scales
    # color and alpha together.
    fade = toString style.unfocusedOpacity;
    darken = pkgs.writeText "unfocused-darken.glsl" ''
      vec4 window(vec2 uv) {
        vec4 c = umbriel_sample(uv);
        return vec4(c.rgb * ${toString (1.0 - style.unfocusedDim)}, c.a) * ${fade};
      }
    '';
    # Crisp frosted glass for opaque apps: Umbriel runs `window_effect` AFTER
    # compositing `opacity = style.opacity` (0.60) over the blurred wallpaper.
    # Live workspace-5 measurements show `foot` (`gamma-correct-blending=yes`)
    # renders a flat `(-5, -5, -4)` RGB below Umbriel's raw `0.60` composite
    # of `#0d0e1c` (Spotify, Helium), and `(-7, -4, -2)` below `#100c19`
    # (EasyEffects, `0.60 * (16-13, 12-14, 25-28) = (+2, -1, -2)`). Subtracting
    # the exact RGB pedestal matches `foot` to `<= 0.08` MAE in both focused
    # and unfocused states while `smoothstep(0.34, 0.58, m)` lifts bright UI
    # elements (`fg = min(c.rgb / 0.60, 1.0)`) back to `[255, 255, 255]`.
    crispGlass = pedestal: dim: alpha:
      pkgs.writeText "crisp-glass.glsl" ''
        vec4 window(vec2 uv) {
          vec4 c = umbriel_sample(uv);
          float m = max(c.r, max(c.g, c.b));
          vec3 glass = max(c.rgb - vec3(${pedestal}) / 255.0, vec3(0.0));
          vec3 fg    = min(c.rgb / ${toString style.opacity}, vec3(1.0));
          float lift = smoothstep(0.34, 0.58, m);
          vec3 rgb   = mix(glass, fg, lift);
          return vec4(rgb * ${toString dim}, c.a) * ${alpha};
        }
      '';
  in {
    programs.umbriel.settings.effects = {
      # Override animations.nix (`in_capture = false`) so crisp-glass and
      # unfocused-darken render in screenshots/captures without affecting
      # `block_capture = true` privacy rules.
      in_capture = lib.mkForce true;
      preset = {
        unfocused-darken = {
          kind = "window";
          shader = "${darken}";
        };
        crisp-glass = {
          kind = "window";
          shader = "${crispGlass "5.0, 5.0, 4.0" "1.0" "1.0"}";
        };
        crisp-glass-darken = {
          kind = "window";
          shader = "${crispGlass "5.0, 5.0, 4.0" (toString (1.0 - style.unfocusedDim)) fade}";
        };
        crisp-glass-ee = {
          kind = "window";
          shader = "${crispGlass "7.0, 4.0, 2.0" "1.0" "1.0"}";
        };
        crisp-glass-ee-darken = {
          kind = "window";
          shader = "${crispGlass "7.0, 4.0, 2.0" (toString (1.0 - style.unfocusedDim)) fade}";
        };
      };
    };

    programs.umbriel.settings = {
      layer_rule = [
        {
          match.namespace = ''^noctalia-(bar-[^"]+|notification|dock|panel|attached-panel|osd|desktop-widget-[^"]*)$'';
          blur = true;
          blur_ignore_alpha = 0.5;
          blur_popups = true;
        }
        # Optimized blur reuses a cached blur of the wallpaper alone, so anything
        # that opens over windows would show the wallpaper instead of them. Blur
        # the live content behind panels, notifications and OSDs; the bar only
        # ever covers the wallpaper and keeps the cheap path.
        # Block capture on notification, clipboard/launcher panel, and OSD
        # overlays so screen shares and screenshots never leak transient secrets
        # or toast contents while keeping noctalia-bar-* visible.
        {
          match.namespace = "^noctalia-(notification|panel|attached-panel|osd)$";
          blur_optimized = false;
          block_capture = true;
        }
      ];

      window_rule = [
        # Blur behind every window (omitting `match` covers windows without an app_id too);
        # blur only shows where an app draws a translucent background (>= 0.4 alpha).
        # Disable client blur requests per window: Umbriel v1.0.0 enables
        # ext_background_effect_v1 by default, and clients such as foot 1.28+ (when its
        # own `blur` option is off) and GTK 4 bind the object with an empty region, which
        # overrides `blur = true`. Keeping `[appearance.blur].client_requests = true`
        # globally still lets Noctalia's layer surfaces publish exact rounded blur masks.
        {
          blur = true;
          blur_client_requests = false;
        }
        # Floating windows (dialogs, pickers, PiP) open over other windows, so
        # the cached wallpaper blur would hide them; blur the live content.
        {
          match.is_floating = true;
          blur_optimized = false;
        }
        {
          match.is_focused = false;
          window_effect = "unfocused-darken";
        }
        # Helium, EasyEffects, and Spotify use `opacity = style.opacity` (0.60)
        # + `blur = true` + `crisp-glass` so their dark backgrounds match `foot`
        # 1:1 while bright UI elements, graphs, and thumbnails lift back to full
        # brightness.
        {
          match.app_id = "^helium$";
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass";
        }
        {
          match = {
            app_id = "^helium$";
            is_focused = false;
          };
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass-darken";
        }
        # Floating incognito Helium quicksearch sized to the Noctalia bar width;
        # omit default_position so Umbriel centers it automatically.
        {
          match.app_id = "^helium-quicksearch$";
          default_floating = true;
          default_maximize = false;
          default_floating_size_px = {
            width = barWidth;
            height = 640;
          };
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass";
        }
        {
          match = {
            app_id = "^helium-quicksearch$";
            is_focused = false;
          };
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass-darken";
        }
        {
          match.app_id = "^com\\.github\\.wwmm\\.easyeffects$";
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass-ee";
        }
        {
          match = {
            app_id = "^com\\.github\\.wwmm\\.easyeffects$";
            is_focused = false;
          };
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass-ee-darken";
        }
        {
          match.app_id = "^spotify$";
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass";
        }
        {
          match = {
            app_id = "^spotify$";
            is_focused = false;
          };
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass-darken";
        }
        {
          match.app_id = "^(org\\.prismlauncher\\.PrismLauncher|PrismLauncher)$";
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass";
        }
        {
          match = {
            app_id = "^(org\\.prismlauncher\\.PrismLauncher|PrismLauncher)$";
            is_focused = false;
          };
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass-darken";
        }
        {
          match.app_id = "^(org\\.openrgb\\.OpenRGB|openrgb)$";
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass";
        }
        {
          match = {
            app_id = "^(org\\.openrgb\\.OpenRGB|openrgb)$";
            is_focused = false;
          };
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass-darken";
        }
        {
          match.app_id = "^(com\\.heroicgameslauncher\\.hgl|heroic)$";
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass";
        }
        {
          match = {
            app_id = "^(com\\.heroicgameslauncher\\.hgl|heroic)$";
            is_focused = false;
          };
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass-darken";
        }
        {
          match.app_id = "^(libreoffice-.*|soffice\\.bin)$";
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass";
        }
        {
          match = {
            app_id = "^(libreoffice-.*|soffice\\.bin)$";
            is_focused = false;
          };
          opacity = style.opacity;
          blur = true;
          window_effect = "crisp-glass-darken";
        }
        # {
        #   match.app_id = "^(steam_app_[0-9]+|gamescope)$";
        #   hdr = "on";
        # }
        # {
        #   match.app_id = "^Minecraft[*]$";
        #   hdr = "fullscreen";
        # }
        {
          match.app_id = "^helium$";
          default_maximize = true;
        }
        # Visible locally, absent from screenshots and screen shares: the
        # password vault and the keyring unlock prompt.
        {
          match.app_id = ["^[Bb]itwarden$" "^gcr-prompter$"];
          block_capture = true;
        }
        # Scratchpad windows too: a share shows what's behind them.
        {
          match.is_scratchpad = true;
          block_capture = true;
        }
        {
          match.title = "^(Picture-in-Picture|Picture in picture)$";
          default_floating = true;
          default_maximize = false;
          default_position = {
            x = 20;
            y = 20;
            anchor = "bottom_right";
          };
        }

        {
          match.app_id = "^dev\\.noctalia\\.UmbrielSharePicker$";
          default_floating = true;
          default_floating_size_px = {
            width = 800;
            height = 600;
          };
        }
      ];
    };
  };
}
