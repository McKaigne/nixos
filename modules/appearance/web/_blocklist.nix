# High-risk & fragile site blocklist for modus-web.
# Enforced in two layers:
#   (a) MV3 exclude_matches on all content_scripts in _mk-extension.nix
#   (b) Synchronous hostname/path check in pause-sync.js, fallback.js, and popup.js
# Leading underscore prevents import-tree from auto-importing this as a module.
let
  wc = d: "*://*.${d}/*";
  exact = d: "*://${d}/*";

  govMil = map wc [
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
    "europa.eu"
    "gob.mx"
    "gob.es"
    "gob.ar"
    "gob.cl"
    "gob.pe"
    "gouv.fr"
    "gouv.ca"
    "gouv.qc.ca"
  ];

  eduLms =
    (map wc [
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
    ])
    ++ [
      (exact "classroom.google.com")
    ];

  financeCrypto = map wc [
    "bank"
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
  ];

  authAndFragile =
    [
      (exact "accounts.google.com")
      (exact "login.microsoftonline.com")
      (exact "login.live.com")
      (exact "id.apple.com")
      (exact "appleid.apple.com")
      (exact "maps.google.com")
      (exact "earth.google.com")
      "*://*.figma.com/design/*"
      "*://*.figma.com/board/*"
      "*://docs.google.com/spreadsheets/*"
      "*://docs.google.com/presentation/*"
    ]
    ++ (map wc [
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

  excludeMatches = govMil ++ eduLms ++ financeCrypto ++ authAndFragile;
in {
  inherit excludeMatches;
}
