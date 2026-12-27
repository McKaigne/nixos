# Shared Noctalia Modus palette role map for the shell (default.nix) and
# greeter (greeter.nix). Ignored by import-tree (leading _).
let
  base = m: {
    primary = m.accent;
    on_primary = m.on-accent;
    secondary = m.accent2;
    on_secondary = m.on-accent;
    tertiary = m.accent3;
    on_tertiary = m.on-accent;
    error = m.red;
    on_error = m.on-accent;
    surface = m.bg-main;
    on_surface = m.fg-main;
    on_surface_variant = m.fg-dim;
    shadow = m.bg-main;
    hover = m.hover;
    on_hover = m.fg-main;
  };
in {
  inherit base;
  shell = m:
    base m
    // {
      surface_container = m.bg-dim;
      outline_variant = m.bg-inactive;
      terminal = let
        names = ["black" "red" "green" "yellow" "blue" "magenta" "cyan" "white"];
        pick = offset:
          builtins.listToAttrs (builtins.genList (i: {
              name = builtins.elemAt names i;
              value = builtins.elemAt m.ansi (offset + i);
            })
            8);
      in {
        normal = pick 0;
        bright = pick 8;
        foreground = m.fg-main;
        background = m.bg-main;
        selection_fg = m.fg-main;
        selection_bg = m.bg-region;
        cursor_text = m.bg-main;
        cursor = m.fg-main;
      };
    };
  greeter = m:
    base m
    // {
      surface_variant = m.bg-dim;
      outline = m.bg-inactive;
    };
}
