(() => {
  "use strict";

  const SKIP_TAGS = new Set([
    "SCRIPT", "STYLE", "NOSCRIPT", "LINK", "META", "HEAD",
    "IMG", "VIDEO", "AUDIO", "CANVAS", "PICTURE", "SVG",
    "IFRAME", "OBJECT", "EMBED", "SOURCE", "TRACK", "MAP", "AREA"
  ]);

  const SURFACE_TAGS = new Set([
    "HEADER", "NAV", "ASIDE", "SECTION", "ARTICLE",
    "FORM", "DIALOG", "TABLE", "THEAD", "TFOOT", "UL", "OL"
  ]);

  const MAX_TOTAL_NODES = 4000;
  const CHUNK_SIZE = 150;
  const MUTATION_DEBOUNCE_MS = 150;

  let processedCount = 0;
  let observer = null;
  let pendingNodes = [];
  let flushTimer = null;
  let idleScheduled = false;

  const parseRgba = (str) => {
    if (!str || str === "transparent") return null;
    const m = str.match(/rgba?\(\s*([\d.]+)[,\s]+([\d.]+)[,\s]+([\d.]+)(?:[,\s/]+([\d.]+))?\s*\)/i);
    if (!m) return null;
    return {
      r: Number(m[1]),
      g: Number(m[2]),
      b: Number(m[3]),
      a: m[4] === undefined ? 1 : Number(m[4])
    };
  };

  const relLum = ({ r, g, b }) => {
    const lin = (c) => {
      const s = c / 255;
      return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
    };
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
  };

  const isNeutral = ({ r, g, b }, tolerance = 35) =>
    Math.max(r, g, b) - Math.min(r, g, b) <= tolerance;

  const hasCuratedEngine = () => {
    const gen = document.querySelector('meta[name="generator"]');
    if (gen && /mediawiki|discourse|sphinx|mkdocs|docusaurus|mdbook|wordpress|hugo|ghost|jekyll|blogger|vitepress|gitbook/i.test(gen.content || "")) {
      return true;
    }
    if (document.querySelector([
      "body.mediawiki",
      "body.rustdoc",
      "body.unified-theme",
      "body.gl-dark",
      "body[data-md-color-scheme]",
      'link[href*="substackcdn.com"]',
      'meta[content*="Substack" i]',
      'meta[property="al:ios:app_name"][content="Medium"]',
      'meta[name="twitter:app:name:iphone"][content="Medium"]',
      'meta[content*="GitLab" i]',
      'meta[content*="Gitea" i]',
      'meta[content*="Forgejo" i]',
      ".s-topbar",
      "#question-header",
      "#main-outlet-wrapper.discourse",
      ".wy-nav-side",
      ".bd-main",
      ".navbar__inner .navbar__brand",
      "#mdbook-content",
      ".VPNav",
      ".sl-container",
      "#__docusaurus"
    ].join(", "))) {
      return true;
    }
    return false;
  };

  const shouldSkipElement = (el) => {
    if (!el || el.nodeType !== Node.ELEMENT_NODE) return true;
    if (SKIP_TAGS.has(el.tagName)) return true;
    if (el.closest("svg, picture, canvas")) return true;
    return false;
  };

  const classifyLightElement = (el) => {
    if (shouldSkipElement(el)) return;
    if (el.hasAttribute("data-modus-bg") || el.hasAttribute("data-modus-fg")) return;

    const cs = getComputedStyle(el);
    if (cs.backgroundImage && cs.backgroundImage.includes("url(")) {
      // Preserve elements with background photos/sprites; only adjust text if needed.
    } else {
      const bg = parseRgba(cs.backgroundColor);
      if (bg && bg.a > 0.15 && isNeutral(bg, 35)) {
        const lum = relLum(bg);
        if (lum >= 0.85) {
          el.setAttribute("data-modus-bg", SURFACE_TAGS.has(el.tagName) ? "surface" : "canvas");
        } else if (lum >= 0.55) {
          el.setAttribute("data-modus-bg", "surface");
        } else if (lum >= 0.14) {
          el.setAttribute("data-modus-bg", "elevated");
        }
      }
    }

    const fg = parseRgba(cs.color);
    if (fg && fg.a > 0.2) {
      const fgLum = relLum(fg);
      if (fgLum < 0.15) {
        el.setAttribute("data-modus-fg", "main");
      } else if (fgLum < 0.35 && isNeutral(fg, 30)) {
        el.setAttribute("data-modus-fg", "dim");
      }
    }

    if (cs.borderTopWidth !== "0px" && cs.borderTopStyle !== "none") {
      const bc = parseRgba(cs.borderTopColor);
      if (bc && bc.a > 0.15 && isNeutral(bc, 30) && relLum(bc) > 0.5) {
        el.setAttribute("data-modus-border", "1");
      }
    }
  };

  const classifyDarkTintElement = (el) => {
    if (shouldSkipElement(el)) return;
    if (el.hasAttribute("data-modus-bg")) return;

    const cs = getComputedStyle(el);
    if (cs.backgroundImage && cs.backgroundImage.includes("url(")) return;

    const bg = parseRgba(cs.backgroundColor);
    if (bg && bg.a > 0.2 && isNeutral(bg, 14) && bg.r <= 40 && bg.g <= 40 && bg.b <= 40) {
      const maxC = Math.max(bg.r, bg.g, bg.b);
      el.setAttribute("data-modus-bg", maxC <= 24 ? "canvas" : "surface");
    }
  };

  const scheduleIdleDrain = (classifier) => {
    if (idleScheduled || pendingNodes.length === 0 || processedCount >= MAX_TOTAL_NODES) return;
    idleScheduled = true;

    const runChunk = (deadline) => {
      idleScheduled = false;
      let count = 0;
      while (
        pendingNodes.length > 0 &&
        processedCount < MAX_TOTAL_NODES &&
        count < CHUNK_SIZE &&
        (!deadline || deadline.timeRemaining() > 2)
      ) {
        const el = pendingNodes.shift();
        classifier(el);
        processedCount++;
        count++;
      }
      if (pendingNodes.length > 0 && processedCount < MAX_TOTAL_NODES) {
        scheduleIdleDrain(classifier);
      }
    };

    if (typeof requestIdleCallback === "function") {
      requestIdleCallback(runChunk, { timeout: 250 });
    } else {
      setTimeout(() => runChunk(null), 16);
    }
  };

  const enqueueSubtree = (root, classifier) => {
    if (!root || processedCount >= MAX_TOTAL_NODES) return;
    if (root.nodeType === Node.ELEMENT_NODE && !shouldSkipElement(root)) {
      pendingNodes.push(root);
    }
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT);
    let node = walker.nextNode();
    while (node && pendingNodes.length + processedCount < MAX_TOTAL_NODES) {
      if (!shouldSkipElement(node)) {
        pendingNodes.push(node);
      }
      node = walker.nextNode();
    }
    scheduleIdleDrain(classifier);
  };

  const startObserver = (classifier) => {
    if (observer || !document.body) return;
    const added = new Set();

    observer = new MutationObserver((mutations) => {
      if (processedCount >= MAX_TOTAL_NODES) {
        observer.disconnect();
        return;
      }
      for (const m of mutations) {
        for (const node of m.addedNodes) {
          if (node.nodeType === Node.ELEMENT_NODE) {
            added.add(node);
          }
        }
      }
      if (added.size === 0 || flushTimer) return;
      flushTimer = setTimeout(() => {
        flushTimer = null;
        const batch = Array.from(added);
        added.clear();
        for (const el of batch) {
          enqueueSubtree(el, classifier);
        }
      }, MUTATION_DEBOUNCE_MS);
    });

    observer.observe(document.body, { childList: true, subtree: true });
  };

  const detectBaseBackground = () => {
    const bodyBg = document.body ? parseRgba(getComputedStyle(document.body).backgroundColor) : null;
    if (bodyBg && bodyBg.a > 0.1) return bodyBg;
    const htmlBg = parseRgba(getComputedStyle(document.documentElement).backgroundColor);
    if (htmlBg && htmlBg.a > 0.1) return htmlBg;
    return null;
  };

  const runFallback = () => {
    const root = document.documentElement;
    if (!root || root.hasAttribute("data-modus-paused")) return;
    if (hasCuratedEngine()) return;

    const baseBg = detectBaseBackground();
    const isPlainHtml =
      baseBg === null &&
      document.styleSheets.length === 0;

    if (isPlainHtml) {
      // Tier 2: Unstyled/plain HTML
      root.setAttribute("data-modus-fallback", "light");
      return;
    }

    const lum = baseBg ? relLum(baseBg) : 1.0;

    if (lum < 0.14) {
      // Tier 1: Already-dark site — nudge neutral dark surfaces to #0d0e1c
      root.setAttribute("data-modus-fallback", "dark-tint");
      if (document.body) {
        enqueueSubtree(document.body, classifyDarkTintElement);
        startObserver(classifyDarkTintElement);
      }
    } else {
      // Tier 3: Complex light site
      root.setAttribute("data-modus-fallback", "light");
      if (document.body) {
        enqueueSubtree(document.body, classifyLightElement);
        startObserver(classifyLightElement);
      }
    }
  };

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

  const init = () => {
    const host = (location.hostname || "").toLowerCase();
    const path = location.pathname || "/";
    if (isBlocklisted(host, path)) {
      if (document.documentElement) {
        document.documentElement.setAttribute("data-modus-paused", "blocklist");
      }
      return;
    }

    chrome.storage.local.get("pausedHosts", (res) => {
      const pausedHosts = res && res.pausedHosts;
      const isPaused = Array.isArray(pausedHosts)
        ? pausedHosts.includes(host)
        : Boolean(pausedHosts && pausedHosts[host]);
      if (isPaused) {
        document.documentElement.setAttribute("data-modus-paused", "1");
        return;
      }
      runFallback();
    });
  };

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", init, { once: true });
  } else {
    init();
  }
})();
