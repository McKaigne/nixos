# Shared Modus Vivendi Tinted KDE color scheme attrset (used by
# appearance/qt/default.nix and programs/krita.nix). Ignored by import-tree.
m: let
  inherit (m) rgb;
  kdeGroup = background: alternate: {
    BackgroundNormal = rgb background;
    BackgroundAlternate = rgb alternate;
    DecorationFocus = rgb m.accent;
    DecorationHover = rgb m.hover;
    ForegroundNormal = rgb m.fg-main;
    ForegroundInactive = rgb m.fg-dim;
    ForegroundActive = rgb m.accent;
    ForegroundLink = rgb m.accent;
    ForegroundVisited = rgb m.accent2;
    ForegroundNegative = rgb m.red;
    ForegroundNeutral = rgb m.yellow-warmer;
    ForegroundPositive = rgb m.green;
  };
in {
  General = {
    ColorScheme = "ModusVivendiTinted";
    Name = "Modus Vivendi Tinted";
  };
  KDE.contrast = 4;
  "Colors:Window" = kdeGroup m.bg-main m.bg-dim;
  "Colors:View" = kdeGroup m.bg-main m.bg-dim;
  "Colors:Button" = kdeGroup m.bg-dim m.bg-inactive;
  "Colors:Header" = kdeGroup m.bg-dim m.bg-main;
  "Colors:Header][Inactive" = kdeGroup m.bg-main m.bg-dim;
  "Colors:Tooltip" = kdeGroup m.bg-dim m.bg-main;
  "Colors:Complementary" = kdeGroup m.bg-main m.bg-dim;
  "Colors:Selection" =
    kdeGroup m.selected m.selected
    // {
      ForegroundNormal = rgb m.on-selected;
      ForegroundActive = rgb m.on-selected;
      ForegroundInactive = rgb m.on-selected;
    };
  WM = {
    activeBackground = rgb m.bg-dim;
    activeForeground = rgb m.fg-main;
    activeBlend = rgb m.fg-main;
    inactiveBackground = rgb m.bg-main;
    inactiveForeground = rgb m.fg-dim;
    inactiveBlend = rgb m.fg-dim;
  };
}
