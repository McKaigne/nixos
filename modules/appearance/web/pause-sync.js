(() => {
  "use strict";

  const BLOCKED_DOMAINS = [
    "europa.eu",
    "instructure.com",
    "blackboard.com",
    "classroom.google.com",
    "gradescope.com",
    "turnitin.com",
    "proctorio.com",
    "respondus.com",
    "schoology.com",
    "bdo.com.ph",
    "bpi.com.ph",
    "metrobank.com.ph",
    "unionbankph.com",
    "landbank.com",
    "securitybank.com",
    "rcbc.com",
    "pnb.com.ph",
    "gcash.com",
    "maya.ph",
    "chase.com",
    "bankofamerica.com",
    "wellsfargo.com",
    "citibank.com",
    "wise.com",
    "paypal.com",
    "stripe.com",
    "adyen.com",
    "squareup.com",
    "revolut.com",
    "monzo.com",
    "schwab.com",
    "fidelity.com",
    "vanguard.com",
    "robinhood.com",
    "coinbase.com",
    "binance.com",
    "kraken.com",
    "accounts.google.com",
    "login.microsoftonline.com",
    "login.live.com",
    "okta.com",
    "auth0.com",
    "duosecurity.com",
    "id.apple.com",
    "appleid.apple.com",
    "icloud.com",
    "photopea.com",
    "miro.com",
    "lucid.app",
    "tinkercad.com",
    "maps.google.com",
    "earth.google.com",
    "openstreetmap.org"
  ];

  const isBlocklisted = (hostname, pathname) => {
    if (!hostname) return false;
    if (/(^|\.)(gov|mil|edu|bank)(\.[a-z]{2,3})?$/i.test(hostname)) return true;
    if (/(^|\.)(ac|gob|gouv)\.[a-z]{2,3}$/i.test(hostname)) return true;
    if (/(^|\.)(pay|checkout|billing|banking|onlinebanking|ebanking|myaccount|sso|oauth|accounts)\./i.test(hostname)) return true;
    if (/(^|\.)(moodle|hsbc)\./i.test(hostname)) return true;

    for (const d of BLOCKED_DOMAINS) {
      if (hostname === d || hostname.endsWith("." + d)) return true;
    }

    if ((hostname === "figma.com" || hostname.endsWith(".figma.com")) && /^\/(design|board)(\/|$)/.test(pathname)) {
      return true;
    }
    if (hostname === "docs.google.com" && /^\/(spreadsheets|presentation)(\/|$)/.test(pathname)) {
      return true;
    }
    return false;
  };

  const host = (location.hostname || "").toLowerCase();
  const path = location.pathname || "/";
  if (!host) return;

  if (isBlocklisted(host, path)) {
    if (document.documentElement) {
      document.documentElement.setAttribute("data-modus-paused", "blocklist");
    }
    return;
  }

  const isHostPaused = (pausedHosts) => {
    if (!pausedHosts) return false;
    if (Array.isArray(pausedHosts)) {
      return pausedHosts.includes(host);
    }
    return Boolean(pausedHosts[host]);
  };

  const applyPauseState = (paused) => {
    const root = document.documentElement;
    if (!root) return;
    if (paused) {
      root.setAttribute("data-modus-paused", "1");
    } else {
      root.removeAttribute("data-modus-paused");
    }
  };

  chrome.storage.local.get("pausedHosts", (res) => {
    if (chrome.runtime.lastError) return;
    applyPauseState(isHostPaused(res && res.pausedHosts));
  });

  chrome.storage.onChanged.addListener((changes, areaName) => {
    if (areaName !== "local" || !changes.pausedHosts) return;
    applyPauseState(isHostPaused(changes.pausedHosts.newValue));
  });
})();
