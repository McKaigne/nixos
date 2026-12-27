# Shared Dark Reader Modus Vivendi Tinted settings generator (browser-agnostic).
# Leading underscore prevents import-tree from auto-importing this as a module.
#
# Helium sets `detectDarkTheme = true` so sites with native dark mode
# (YouTube, Reddit, GitHub, Discord, etc.) render natively without CSS hacks,
# while light-only sites fall back to Modus Vivendi Tinted (#0d0e1c).
# LibreWolf keeps `detectDarkTheme = false` + `immediateModify = true` because
# `browser.tabs.allow_transparent_browser = true` leaves unstyled viewports
# transparent, which would trigger false-positive native-dark skips.
{
  m,
  detectDarkTheme,
}: let
  apexAndWc = d: [
    d
    "*.${d}"
  ];

  # High-risk & canvas-heavy domains excluded in both browsers (gov/mil,
  # academic/LMS, banking/payments/crypto, SSO/auth portals, canvas editors).
  disabledFor =
    (map (d: "*.${d}") [
      "gov"
      "gov.uk"
      "gov.ph"
      "gov.au"
      "gov.ca"
      "gov.sg"
      "gov.in"
      "gov.br"
      "gov.jp"
      "gov.de"
      "gov.fr"
      "gov.cn"
      "mil"
      "mil.uk"
      "mil.ph"
      "mil.au"
      "gob.mx"
      "gob.es"
      "gob.ar"
      "gob.cl"
      "gob.pe"
      "gouv.fr"
      "gouv.ca"
      "gouv.qc.ca"
      "edu"
      "edu.ph"
      "edu.au"
      "edu.sg"
      "edu.cn"
      "edu.hk"
      "edu.tw"
      "edu.in"
      "edu.my"
      "ac.uk"
      "ac.jp"
      "ac.kr"
      "ac.in"
      "ac.nz"
      "ac.za"
      "bank"
    ])
    ++ [
      "classroom.google.com"
      "accounts.google.com"
      "login.microsoftonline.com"
      "login.live.com"
      "id.apple.com"
      "appleid.apple.com"
      "figma.com/design"
      "*.figma.com/design"
      "figma.com/board"
      "*.figma.com/board"
    ]
    ++ (builtins.concatMap apexAndWc [
      "europa.eu"
      "instructure.com"
      "blackboard.com"
      "gradescope.com"
      "turnitin.com"
      "proctorio.com"
      "respondus.com"
      "moodle.org"
      "moodle.com"
      "moodlecloud.com"
      "schoology.com"
      "bdo.com.ph"
      "bpi.com.ph"
      "metrobank.com.ph"
      "unionbankph.com"
      "landbank.com"
      "securitybank.com"
      "rcbc.com"
      "pnb.com.ph"
      "gcash.com"
      "maya.ph"
      "chase.com"
      "bankofamerica.com"
      "wellsfargo.com"
      "citibank.com"
      "hsbc.com"
      "hsbc.co.uk"
      "hsbc.com.ph"
      "hsbc.com.sg"
      "hsbc.com.hk"
      "wise.com"
      "paypal.com"
      "stripe.com"
      "adyen.com"
      "squareup.com"
      "revolut.com"
      "monzo.com"
      "schwab.com"
      "fidelity.com"
      "vanguard.com"
      "robinhood.com"
      "coinbase.com"
      "binance.com"
      "kraken.com"
      "okta.com"
      "auth0.com"
      "duosecurity.com"
      "icloud.com"
      "photopea.com"
      "miro.com"
      "lucid.app"
      "tinkercad.com"
      "openstreetmap.org"
    ]);
in
  builtins.toJSON {
    enabled = true;
    enabledByDefault = true;
    inherit detectDarkTheme disabledFor;
    syncSettings = false;
    automation = {
      enabled = false;
      mode = "";
      behavior = "OnOff";
    };
    theme = {
      mode = 1;
      brightness = 100;
      contrast = 100;
      grayscale = 0;
      sepia = 0;
      useFont = false;
      fontFamily = "Open Sans";
      textStroke = 0;
      engine = "dynamicTheme";
      stylesheet = "";
      darkSchemeBackgroundColor = m.bg-main;
      darkSchemeTextColor = m.fg-main;
      lightSchemeBackgroundColor = m.operandi.bg-dim;
      lightSchemeTextColor = m.operandi.fg-main;
      scrollbarColor = "";
      selectionColor = "auto";
      styleSystemControls = false;
      lightColorScheme = "Default";
      darkColorScheme = "Default";
      immediateModify = true;
    };
  }
