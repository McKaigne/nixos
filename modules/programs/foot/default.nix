{
  flake.modules.homeManager.foot = {
    config,
    lib,
    ...
  }: let
    style = import ../../appearance/_style.nix;
    m = import ../../appearance/_modus.nix;
    features = "calt,ss01,ss02,cv01,cv02,cv09,cv11,cv13,cv15";
    # Noto Sans Math renders all five deus-line mode shapes (`○ △ ◇ ⬠ ⬡`)
    # at uniform stroke weight and cap-height, matching GUI Emacs.
    fallback = "Noto Sans Math:size=${toString style.fontSize}, ${style.iconFont}:size=${toString style.fontSize}";
  in {
    programs.foot = {
      enable = true;
      settings = {
        main = {
          font = "${style.font}:size=${toString style.fontSize}:fontfeatures=${features}, ${fallback}";
          font-bold = "${style.boldFont}:weight=bold:size=${toString style.fontSize}:fontfeatures=${features}, ${fallback}";
          font-italic = "${style.italicFont}:slant=italic:size=${toString style.fontSize}:fontfeatures=${features}, ${fallback}";
          font-bold-italic = "${style.boldItalicFont}:weight=bold:slant=italic:size=${toString style.fontSize}:fontfeatures=${features}, ${fallback}";
          line-height = toString (style.fontSize * 1.42);
          letter-spacing = 0;
          box-drawings-uses-font-glyphs = "no";
          dpi-aware = "no";
          gamma-correct-blending = "yes";
          pad = "12x12";
          initial-color-theme = "dark";
          # Prevent untrusted terminal programs from spoofing window titles.
          locked-title = "yes";
        };
        # Allow OSC 52 writes (e.g. TTY Emacs copy) while blocking clipboard reads.
        security.osc52 = "copy-enabled";
        scrollback.lines = 10000;
        # Modus Vivendi. Glass only where nothing set a color: the default
        # background. Colors an app picks on purpose (Tide's segments, status
        # bars) stay solid.
        colors-dark =
          {
            alpha = style.opacity;
            foreground = m.bare m.fg-main;
            background = m.bare m.bg-main;
            selection-foreground = m.bare m.fg-main;
            selection-background = m.bare m.bg-region;
            cursor = "${m.bare m.bg-main} ${m.bare m.fg-main}";
          }
          // lib.listToAttrs (lib.imap0 (i: color: {
              name =
                if i < 8
                then "regular${toString i}"
                else "bright${toString (i - 8)}";
              value = m.bare color;
            })
            m.ansi);
        cursor.style = "block";
      };
    };

    xdg.configFile."foot/foot.ini".force = true;
  };
}
