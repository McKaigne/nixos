# One place for the desktop's shared look. Umbriel, the Noctalia bar and panels,
# foot, GTK and the fonts all read from here. Ignored by import-tree (leading _).
rec {
  # Lilex + IBM Plex typography stack:
  # - Lilex: sole code/monospace font (calt + ss01,ss02,cv01,cv02,cv09,cv11,cv13,cv15 baked in)
  # - IBM Plex Sans: primary UI & documentation prose
  # - IBM Plex Serif: editorial headings, EPUBs & dictionary
  # - IBM Plex Sans Condensed: compact chrome, status badges, line numbers & metadata
  font = "Lilex";
  sansFont = "IBM Plex Sans";
  serifFont = "IBM Plex Serif";
  condensedFont = "IBM Plex Sans Condensed";
  boldFont = "Lilex";
  italicFont = "Lilex";
  boldItalicFont = "Lilex";
  iconFont = "Symbols Nerd Font Mono";

  # Font sizes (pt for native apps, px for web engines) on a unified 96 DPI
  # baseline across both hyde and castor for comfortable low-strain reading:
  # - 12.75pt code/terminal (17px @ 96 DPI, 10px cell width / ~192 cols on 1080p,
  #   >1.15px stems, 21.2' cap on hyde @ 70cm & 12.1'/16.3' on castor @ 45cm)
  # - 12pt UI chrome (16px @ 96 DPI)
  # - 17px web body & mono / 0px min (exact dual-host optimum matching 17px
  #   Emacs/Foot: 21.2' cap on hyde, 16.3' cap / 12.0' x-ht on castor,
  #   >=1.16px stems on both IBM Plex Sans & Lilex; UI/Sidebery stay 16px)
  fontSize = 12.75;
  uiFontSize = 12;
  webFontSize = 17;
  webMonoFontSize = 17;
  webMinFontSize = 0;

  # Background translucency for the bar, panels, terminals and GTK apps. The
  # tint is Modus Vivendi Tinted's deep navy-black, so at 0.6 the wallpaper still shows as
  # a soft glow. Text and images stay opaque; the compositor blurs whatever
  # shows through.
  opacity = 0.6;

  # Frosted glass. Each pass halves the image: much past 4-5 passes the
  # wallpaper collapses into one flat color and the glass looks solid instead
  # of blurrier.
  blur = {
    passes = 4;
    radius = 8;
  };

  # Corner radius shared by windows and the bar.
  radius = 12;

  # Gap between windows; the floating bar is inset by the same amount.
  gap = 8;

  # A lone column is half the viewport (screen minus outer gaps):
  # 0.5 * (width - 2*gap + gap) - gap, centered, so each side margin is
  # width/4 + 3*gap/4 (486px margin, 948px bar width at 1920 wide).
  barGeometry = width: let
    paneMargin =
      if width == null
      then 486
      else width / 4 + 3 * gap / 4;
    barWidth =
      if width == null
      then 948
      else width - 2 * paneMargin;
  in {
    inherit paneMargin barWidth;
  };

  # Unfocused windows are darkened by this fraction; their transparency
  # matches the focused window's (opacity 1.0 = unchanged), so only the
  # shade tells them apart. Focus has no border or title bar.
  unfocusedDim = 0.1;
  unfocusedOpacity = 1.0;
}
