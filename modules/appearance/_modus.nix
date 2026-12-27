# Modus Vivendi Tinted, the one color theme for the whole desktop: the same
# values as Emacs's built-in modus-vivendi-tinted (modus-themes 5), so every
# app matches Emacs. Ignored by import-tree (leading _).
let
  hexDigits = {
    "0" = 0; "1" = 1; "2" = 2; "3" = 3; "4" = 4; "5" = 5; "6" = 6; "7" = 7;
    "8" = 8; "9" = 9; "a" = 10; "b" = 11; "c" = 12; "d" = 13; "e" = 14; "f" = 15;
  };
  byte = s: i: hexDigits.${builtins.substring i 1 s} * 16 + hexDigits.${builtins.substring (i + 1) 1 s};
in rec {
  bg-main = "#0d0e1c";
  bg-dim = "#1d2235";
  bg-inactive = "#2b3045";
  bg-active = "#4a4f69";
  border = "#61647a";
  fg-main = "#ffffff";
  fg-dim = "#989898";
  fg-alt = "#c6daff";

  bg-region = "#555a66";
  bg-completion = "#483d8a";
  bg-hover = "#45605e";

  red = "#ff5f59";
  green = "#44bc44";
  yellow = "#d0bc00";
  blue = "#2fafff";
  magenta = "#feacd0";
  cyan = "#00d3d0";

  red-warmer = "#ff6b55";
  green-warmer = "#75c13e";
  yellow-warmer = "#fec43f";
  blue-warmer = "#79a8ff";
  magenta-warmer = "#f78fe7";
  cyan-warmer = "#4ae2f0";

  red-cooler = "#ff7f86";
  green-cooler = "#11c777";
  yellow-cooler = "#dfaf7a";
  blue-cooler = "#00bcff";
  magenta-cooler = "#b6a0ff";
  cyan-cooler = "#6ae4b9";

  red-intense = "#ff5f5f";
  green-intense = "#44df44";
  yellow-intense = "#efef00";
  blue-intense = "#338fff";
  magenta-intense = "#ff66ff";
  cyan-intense = "#00eff0";

  bg-red-intense = "#9d1f1f";
  bg-blue-intense = "#1640b0";
  bg-blue-subtle = "#242679";
  bg-red-nuanced = "#3a0c14";

  red-faint = "#ef8386";
  cyan-faint = "#9ac8e0";
  yellow-faint = "#d2b580";
  bg-added = "#003a2f";
  fg-added = "#a0e0a0";
  bg-removed = "#4f1127";
  fg-removed = "#ffbfbf";
  bg-changed = "#363300";
  fg-changed = "#efef80";

  # Code colors, as modus-vivendi-tinted assigns them in Emacs.
  syntax = {
    keyword = blue-warmer;
    string = blue;
    comment = red-faint;
    docstring = cyan-faint;
    fnname = magenta-warmer;
    type = green-cooler;
    constant = magenta-cooler;
    variable = cyan-warmer;
    builtin = magenta;
    preprocessor = red-cooler;
    property = cyan-warmer;
    regexp = green-cooler;
    identifier = yellow-faint;
  };

  # Modus's own accents (accent-0, -1, -2): focus, links and indicators.
  accent = magenta-cooler;
  accent2 = cyan;
  accent3 = magenta-warmer;
  on-accent = bg-main;
  # Selected items and hover, as Modus draws them: dark blue and teal-grey
  # behind the normal text, never a bright accent fill.
  selected = bg-completion;
  on-selected = fg-main;
  hover = bg-hover;

  # Modus's 16 terminal colors (bg-term-*): base hues, then the warmer and
  # cooler variants as the bright ones.
  ansi = [
    "#000000" red green yellow blue magenta cyan "#a6a6a6"
    "#595959" red-warmer green-cooler yellow-warmer blue-warmer magenta-cooler cyan-cooler "#ffffff"
  ];

  # "#79a8ff" -> "79a8ff"
  bare = c: builtins.substring 1 6 c;
  # "#79a8ff" -> "121,168,255"
  rgb = c: "${toString (byte c 1)},${toString (byte c 3)},${toString (byte c 5)}";
  # "#79a8ff" -> [121 168 255]
  rgbList = c: [(byte c 1) (byte c 3) (byte c 5)];
  # "#79a8ff" -> 7973119 (0xRRGGBB as decimal integer, e.g. for LibreOffice)
  dec = c: (byte c 1) * 65536 + (byte c 3) * 256 + (byte c 5);
  # "#79a8ff" 0.8 -> "rgba(121, 168, 255, 0.8)"
  rgba = c: a: "rgba(${toString (byte c 1)}, ${toString (byte c 3)}, ${toString (byte c 5)}, ${toString a})";

  # Modus Operandi, the light twin, for Noctalia's light mode only.
  operandi = rec {
    bg-main = "#ffffff";
    bg-dim = "#f2f2f2";
    bg-inactive = "#e0e0e0";
    bg-active = "#c4c4c4";
    border = "#9f9f9f";
    fg-main = "#000000";
    fg-dim = "#595959";
    bg-region = "#bdbdbd";
    red = "#a60000";
    green = "#006800";
    yellow = "#6f5500";
    blue = "#0031a9";
    magenta = "#721045";
    cyan = "#005e8b";
    blue-warmer = "#3548cf";
    magenta-cooler = "#531ab6";
    cyan-cooler = "#005f5f";
    magenta-warmer = "#8f0075";
    red-warmer = "#972500";
    green-cooler = "#00663f";
    yellow-warmer = "#884900";
    bg-completion = "#c0deff";
    bg-hover = "#b2e4dc";
    red-intense = "#d00000";
    green-intense = "#008900";
    yellow-intense = "#808000";
    blue-intense = "#0000ff";
    magenta-intense = "#dd22dd";
    cyan-intense = "#008899";
    accent = blue;
    accent2 = magenta-warmer;
    accent3 = cyan;
    on-accent = bg-main;
    selected = bg-completion;
    on-selected = fg-main;
    hover = bg-hover;
    ansi = [
      "#000000" red green yellow blue magenta cyan "#a6a6a6"
      "#595959" red-warmer green-cooler yellow-warmer blue-warmer magenta-cooler cyan-cooler "#ffffff"
    ];
  };
}
