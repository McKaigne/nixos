let
  style = import ../../appearance/_style.nix;
in {
  flake.modules.homeManager."desktop-umbriel" = {pkgs, ...}: let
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
    # Selective Modus frosted glass for opaque apps: Umbriel only runs its
    # backdrop blur pass when rule `opacity < 1.0` (or client surface alpha < 1).
    # Pairing `opacity = 0.99` with this shader triggers backdrop blur while
    # dropping only dark Modus backgrounds (linear luminance < 0.035) to
    # `style.opacity` (0.60), keeping text, graphs, and controls at full brightness.
    modusGlass = dim: alpha:
      pkgs.writeText "modus-glass.glsl" ''
        vec4 window(vec2 uv) {
          vec4 c = umbriel_sample(uv);
          if (c.a < 0.05) return c * ${alpha};
          vec3 rgb = c.rgb / c.a;
          float lum = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
          if (lum < 0.035) {
            return vec4(rgb * ${toString dim} * ${toString style.opacity}, ${toString style.opacity}) * ${alpha};
          }
          return vec4(c.rgb * ${toString dim}, c.a) * ${alpha};
        }
      '';
  in {
    programs.umbriel.settings.effects.preset = {
      unfocused-darken = {
        kind = "window";
        shader = "${darken}";
      };
      modus-glass = {
        kind = "window";
        shader = "${modusGlass "1.0" "1.0"}";
      };
      modus-glass-darken = {
        kind = "window";
        shader = "${modusGlass (toString (1.0 - style.unfocusedDim)) fade}";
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
        # Helium inherits Modus Vivendi Tinted from GTK (`use_system = true`)
        # and gets subtle frosted glass over the wallpaper without washing out
        # web content.
        {
          match.app_id = "^helium$";
          opacity = 0.86;
          blur = true;
        }
        # EasyEffects uses an opaque Kirigami palette (`ModusVivendiTintedEasyEffects`);
        # `opacity = 0.99` triggers Umbriel's backdrop blur pass while `modus-glass`
        # selectively turns only dark backgrounds translucent, keeping graphs and
        # labels crisp.
        {
          match.app_id = "^com\\.github\\.wwmm\\.easyeffects$";
          opacity = 0.99;
          blur = true;
          window_effect = "modus-glass";
        }
        {
          match = {
            app_id = "^com\\.github\\.wwmm\\.easyeffects$";
            is_focused = false;
          };
          opacity = 0.99;
          blur = true;
          window_effect = "modus-glass-darken";
        }
        # Spicetify Hazy renders a smooth album-cover gradient behind its UI, so
        # uniform `opacity = 0.84` + `blur` blends Hazy with the desktop wallpaper
        # without hard luminance cutoffs.
        {
          match.app_id = "^spotify$";
          opacity = 0.84;
          blur = true;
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
