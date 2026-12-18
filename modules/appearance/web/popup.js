(() => {
  "use strict";

  const statusBadge = document.getElementById("status-badge");
  const currentHostEl = document.getElementById("current-host");
  const toggleBtn = document.getElementById("toggle-btn");
  const pausedList = document.getElementById("paused-list");
  const pausedEmpty = document.getElementById("paused-empty");

  const BLOCKED_DOMAINS = [
    "europa.eu", "instructure.com", "blackboard.com", "classroom.google.com",
    "gradescope.com", "turnitin.com", "proctorio.com", "respondus.com",
    "schoology.com", "bdo.com.ph", "bpi.com.ph", "metrobank.com.ph",
    "unionbankph.com", "landbank.com", "securitybank.com", "rcbc.com",
    "pnb.com.ph", "gcash.com", "maya.ph", "chase.com", "bankofamerica.com",
    "wellsfargo.com", "citibank.com", "wise.com", "paypal.com", "stripe.com",
    "adyen.com", "squareup.com", "revolut.com", "monzo.com", "schwab.com",
    "fidelity.com", "vanguard.com", "robinhood.com", "coinbase.com",
    "binance.com", "kraken.com", "accounts.google.com",
    "login.microsoftonline.com", "login.live.com", "okta.com", "auth0.com",
    "duosecurity.com", "id.apple.com", "appleid.apple.com", "icloud.com",
    "photopea.com", "miro.com", "lucid.app", "tinkercad.com",
    "maps.google.com", "earth.google.com", "openstreetmap.org"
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
    if ((hostname === "figma.com" || hostname.endsWith(".figma.com")) && /^\/(design|board)(\/|$)/.test(pathname)) return true;
    if (hostname === "docs.google.com" && /^\/(spreadsheets|presentation)(\/|$)/.test(pathname)) return true;
    return false;
  };

  let activeHost = "";
  let activePath = "/";
  let pausedMap = {};

  const normalizeMap = (raw) => {
    if (!raw) return {};
    if (Array.isArray(raw)) {
      const obj = {};
      for (const h of raw) {
        if (typeof h === "string" && h) obj[h.toLowerCase()] = true;
      }
      return obj;
    }
    const obj = {};
    for (const [k, v] of Object.entries(raw)) {
      if (v && k) obj[k.toLowerCase()] = true;
    }
    return obj;
  };

  const render = () => {
    const blocked = isBlocklisted(activeHost, activePath);
    const isPaused = Boolean(activeHost && pausedMap[activeHost]);

    if (!activeHost) {
      currentHostEl.textContent = "Internal / non-web page";
      statusBadge.textContent = "N/A";
      statusBadge.className = "badge badge-unavailable";
      toggleBtn.disabled = true;
      toggleBtn.textContent = "Unavailable on this page";
      toggleBtn.className = "btn";
    } else if (blocked) {
      currentHostEl.textContent = activeHost;
      statusBadge.textContent = "Protected (high-risk blocklist)";
      statusBadge.className = "badge badge-protected";
      toggleBtn.disabled = true;
      toggleBtn.textContent = "Protected by blocklist";
      toggleBtn.className = "btn";
    } else if (isPaused) {
      currentHostEl.textContent = activeHost;
      statusBadge.textContent = "Paused";
      statusBadge.className = "badge badge-paused";
      toggleBtn.disabled = false;
      toggleBtn.textContent = "Resume on this site";
      toggleBtn.className = "btn btn-resume";
    } else {
      currentHostEl.textContent = activeHost;
      statusBadge.textContent = "Active";
      statusBadge.className = "badge badge-active";
      toggleBtn.disabled = false;
      toggleBtn.textContent = "Pause on this site";
      toggleBtn.className = "btn";
    }

    const hosts = Object.keys(pausedMap).sort();
    pausedList.textContent = "";
    if (hosts.length === 0) {
      pausedEmpty.classList.remove("hidden");
    } else {
      pausedEmpty.classList.add("hidden");
      for (const host of hosts) {
        const li = document.createElement("li");
        li.className = "paused-item";

        const span = document.createElement("span");
        span.className = "paused-host";
        span.textContent = host;

        const btn = document.createElement("button");
        btn.type = "button";
        btn.className = "remove-btn";
        btn.textContent = "Resume";
        btn.addEventListener("click", () => {
          delete pausedMap[host];
          chrome.storage.local.set({ pausedHosts: pausedMap }, render);
        });

        li.appendChild(span);
        li.appendChild(btn);
        pausedList.appendChild(li);
      }
    }
  };

  toggleBtn.addEventListener("click", () => {
    if (!activeHost) return;
    if (pausedMap[activeHost]) {
      delete pausedMap[activeHost];
    } else {
      pausedMap[activeHost] = true;
    }
    chrome.storage.local.set({ pausedHosts: pausedMap }, render);
  });

  chrome.tabs.query({ active: true, currentWindow: true }, (tabs) => {
    const tab = tabs && tabs[0];
    if (tab && tab.url) {
      try {
        const url = new URL(tab.url);
        if (url.protocol === "http:" || url.protocol === "https:") {
          activeHost = url.hostname.toLowerCase();
          activePath = url.pathname || "/";
        }
      } catch (_) {
        activeHost = "";
      }
    }

    chrome.storage.local.get("pausedHosts", (res) => {
      pausedMap = normalizeMap(res && res.pausedHosts);
      render();
    });
  });
})();
