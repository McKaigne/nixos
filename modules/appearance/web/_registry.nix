# Canonical registry of engine and curated site stylesheets for modus-web
# (Chromium MV3) and Phase 2 Gecko userContent.css.
# Leading underscore prevents import-tree from auto-importing this as a module.
let
  mkEngine = file: {
    inherit file;
    matches = ["<all_urls>"];
  };

  # Wildcard subdomain match (*://*.domain/* matches both domain and *.domain in MV3).
  mkSite = file: domains: {
    inherit file domains;
    matches = map (d: "*://*.${d}/*") domains;
  };

  # Exact host match (useful when subdomains are owned by separate stylesheets,
  # e.g. www.google.* vs docs.google.com / gemini.google.com / aistudio.google.com).
  mkExactSite = file: domains: {
    inherit file domains;
    matches = map (d: "*://${d}/*") domains;
  };

  engines = [
    (mkEngine "engines/mediawiki.css")
    (mkEngine "engines/stackexchange.css")
    (mkEngine "engines/discourse.css")
    (mkEngine "engines/substack.css")
    (mkEngine "engines/medium.css")
    (mkEngine "engines/sphinx-rtd.css")
    (mkEngine "engines/mkdocs.css")
    (mkEngine "engines/docusaurus.css")
    (mkEngine "engines/rustdoc-mdbook.css")
    (mkEngine "engines/modern-docs.css")
    (mkEngine "engines/git-forges.css")
    (mkEngine "engines/prose-blogs.css")
  ];

  sites = [
    # --- sites/search-ai/ (25) ---
    (mkExactSite "sites/search-ai/google-search.css" [
      "www.google.com"
      "www.google.co.uk"
      "www.google.de"
      "www.google.fr"
      "www.google.ca"
      "www.google.com.au"
      "www.google.co.jp"
      "www.google.co.in"
    ])
    (mkSite "sites/search-ai/brave-search.css" [
      "search.brave.com"
    ])
    (mkSite "sites/search-ai/duckduckgo.css" [
      "duckduckgo.com"
      "html.duckduckgo.com"
      "lite.duckduckgo.com"
    ])
    (mkSite "sites/search-ai/searxng.css" [
      "searx.org"
      "searx.be"
      "searxng.site"
      "paulgo.io"
      "priv.au"
    ])
    (mkSite "sites/search-ai/bing.css" [
      "bing.com"
    ])
    (mkSite "sites/search-ai/startpage.css" [
      "startpage.com"
    ])
    (mkSite "sites/search-ai/yahoo.css" [
      "search.yahoo.com"
      "yahoo.com"
    ])
    (mkSite "sites/search-ai/kagi.css" [
      "kagi.com"
    ])

    (mkSite "sites/search-ai/chatgpt.css" [
      "chatgpt.com"
      "chat.openai.com"
    ])
    (mkSite "sites/search-ai/claude.css" [
      "claude.ai"
    ])
    (mkSite "sites/search-ai/gemini.css" [
      "gemini.google.com"
    ])
    (mkSite "sites/search-ai/perplexity.css" [
      "perplexity.ai"
    ])
    (mkSite "sites/search-ai/deepseek.css" [
      "chat.deepseek.com"
      "deepseek.com"
    ])
    (mkSite "sites/search-ai/grok.css" [
      "grok.com"
    ])
    (mkSite "sites/search-ai/huggingface.css" [
      "huggingface.co"
      "hf.co"
    ])
    (mkSite "sites/search-ai/openrouter.css" [
      "openrouter.ai"
    ])
    (mkSite "sites/search-ai/aistudio.css" [
      "aistudio.google.com"
    ])

    (mkSite "sites/search-ai/github.css" [
      "github.com"
      "gist.github.com"
      "github.blog"
    ])
    (mkSite "sites/search-ai/nixos.css" [
      "nixos.org"
      "search.nixos.org"
      "wiki.nixos.org"
      "nixos.wiki"
      "discourse.nixos.org"
      "mynixos.com"
      "noogle.dev"
    ])
    (mkSite "sites/search-ai/archlinux.css" [
      "archlinux.org"
      "wiki.archlinux.org"
      "aur.archlinux.org"
      "bbs.archlinux.org"
    ])
    (mkSite "sites/search-ai/emacs-ecosystem.css" [
      "gnu.org"
      "elpa.gnu.org"
      "melpa.org"
      "emacswiki.org"
      "protesilaos.com"
      "orgmode.org"
      "karthinks.com"
      "sachachua.com"
    ])
    (mkSite "sites/search-ai/lang-hubs.css" [
      "python.org"
      "pypi.org"
      "rust-lang.org"
      "crates.io"
      "docs.rs"
      "go.dev"
      "pkg.go.dev"
      "npmjs.com"
      "typescriptlang.org"
      "cppreference.com"
      "haskell.org"
      "hackage.haskell.org"
    ])
    (mkSite "sites/search-ai/mdn-devdocs.css" [
      "developer.mozilla.org"
      "devdocs.io"
      "caniuse.com"
    ])
    (mkSite "sites/search-ai/academic.css" [
      "arxiv.org"
      "scholar.google.com"
      "semanticscholar.org"
      "acm.org"
      "dl.acm.org"
      "ieee.org"
      "ieeexplore.ieee.org"
      "openreview.net"
      "mathworld.wolfram.com"
      "oeis.org"
      "ncatlab.org"
    ])
    (mkSite "sites/search-ai/keyboard-drivers.css" [
      "usevia.app"
      "vial.rocks"
      "get.vial.today"
      "remap-keys.app"
      "qmk.fm"
      "config.qmk.fm"
      "akkogear.com"
      "cloud.akkogear.com"
      "epomaker.com"
      "wooting.io"
      "wootility.io"
      "oryx.zsa.io"
    ])

    # --- sites/media-social/ (24) ---
    (mkSite "sites/media-social/youtube.css" [
      "youtube.com"
      "youtu.be"
      "music.youtube.com"
    ])
    (mkSite "sites/media-social/twitch.css" [
      "twitch.tv"
    ])
    (mkSite "sites/media-social/spotify-web.css" [
      "open.spotify.com"
      "spotify.com"
    ])
    (mkSite "sites/media-social/netflix.css" [
      "netflix.com"
      "www.primevideo.com"
      "www.disneyplus.com"
    ])
    (mkSite "sites/media-social/audio-indie.css" [
      "bandcamp.com"
      "soundcloud.com"
      "last.fm"
      "musicbrainz.org"
      "genius.com"
    ])
    (mkSite "sites/media-social/video-alt.css" [
      "vimeo.com"
      "odysee.com"
      "nebula.tv"
      "peertube.tv"
      "dailymotion.com"
      "crunchyroll.com"
    ])
    (mkSite "sites/media-social/myanimelist.css" [
      "myanimelist.net"
    ])
    (mkSite "sites/media-social/anilist.css" [
      "anilist.co"
    ])
    (mkSite "sites/media-social/mangadex.css" [
      "mangadex.org"
    ])
    (mkSite "sites/media-social/anime-ecosystem.css" [
      "everythingmoe.com"
      "anidb.net"
      "kitsu.app"
      "kitsu.io"
      "livechart.me"
      "anime-planet.com"
      "animenewsnetwork.com"
      "miruro.tv"
      "miruro.to"
      "animepahe.ru"
      "animepahe.org"
      "anizone.to"
      "hianime.to"
      "kaido.to"
      "anikoto.to"
      "mangafire.to"
      "weebcentral.com"
      "mangago.me"
      "bato.to"
      "comix.to"
      "atsumaru.moe"
      "mangaball.net"
      "mangabaka.dev"
      "comick.io"
      "mangaupdates.com"
      "vndb.org"
      "nyaa.si"
      "novelupdates.com"
      "novelbuddy.com"
      "ranobes.top"
      "j-novel.club"
      "global.bookwalker.jp"
      "webtoons.com"
      "mangaplus.shueisha.co.jp"
    ])

    (mkSite "sites/media-social/reddit.css" [
      "reddit.com"
      "old.reddit.com"
      "new.reddit.com"
    ])
    (mkSite "sites/media-social/hackernews.css" [
      "news.ycombinator.com"
    ])
    (mkSite "sites/media-social/lobsters.css" [
      "lobste.rs"
    ])
    (mkSite "sites/media-social/bluesky.css" [
      "bsky.app"
    ])
    (mkSite "sites/media-social/fediverse.css" [
      "mastodon.social"
      "mastodon.online"
      "fosstodon.org"
      "hachyderm.io"
      "infosec.exchange"
      "lemmy.world"
      "lemmy.ml"
      "kbin.social"
    ])
    (mkSite "sites/media-social/x-twitter.css" [
      "x.com"
      "twitter.com"
    ])
    (mkSite "sites/media-social/discord.css" [
      "discord.com"
      "ptb.discord.com"
      "canary.discord.com"
    ])
    (mkSite "sites/media-social/messaging.css" [
      "web.whatsapp.com"
      "web.telegram.org"
      "app.element.io"
      "slack.com"
      "app.slack.com"
      "teams.microsoft.com"
      "messenger.com"
    ])
    (mkSite "sites/media-social/social-mainstream.css" [
      "pinterest.com"
    ])
    (mkSite "sites/media-social/facebook.css" [
      "www.facebook.com"
      "m.facebook.com"
      "web.facebook.com"
      "www.messenger.com"
    ])
    (mkSite "sites/media-social/instagram.css" [
      "www.instagram.com"
      "www.threads.net"
    ])
    (mkSite "sites/media-social/linkedin.css" [
      "www.linkedin.com"
    ])
    (mkSite "sites/media-social/ao3.css" [
      "archiveofourown.org"
    ])
    (mkSite "sites/media-social/fiction-reading.css" [
      "www.fanfiction.net"
      "m.fanfiction.net"
      "www.royalroad.com"
      "www.wattpad.com"
      "www.scribblehub.com"
      "www.webnovel.com"
      "forums.spacebattles.com"
      "forums.sufficientvelocity.com"
      "www.gutenberg.org"
      "standardebooks.org"
      "archive.org"
      "openlibrary.org"
      "www.goodreads.com"
      "app.thestorygraph.com"
      "www.pixiv.net"
      "www.tumblr.com"
      "www.deviantart.com"
    ])

    # --- sites/prod-news/ (15) ---
    (mkSite "sites/prod-news/gmail.css" [
      "mail.google.com"
    ])
    (let
      base = mkSite "sites/prod-news/google-workspace.css" [
        "drive.google.com"
        "docs.google.com"
        "sheets.google.com"
        "slides.google.com"
        "calendar.google.com"
        "keep.google.com"
        "meet.google.com"
        "chat.google.com"
        "photos.google.com"
        "contacts.google.com"
        "tasks.google.com"
        "translate.google.com"
        "maps.google.com"
        "earth.google.com"
        "news.google.com"
        "finance.google.com"
        "books.google.com"
        "play.google.com"
        "fonts.google.com"
        "forms.google.com"
        "sites.google.com"
        "colab.research.google.com"
        "console.cloud.google.com"
        "analytics.google.com"
        "voice.google.com"
      ];
    in
      base
      // {
        matches = base.matches ++ ["*://www.google.com/maps*"];
      })
    (mkSite "sites/prod-news/microsoft-365.css" [
      "office.com"
      "outlook.live.com"
      "outlook.office.com"
      "onedrive.live.com"
      "sharepoint.com"
    ])
    (mkSite "sites/prod-news/proton-mail.css" [
      "proton.me"
      "mail.proton.me"
      "drive.proton.me"
      "calendar.proton.me"
      "account.proton.me"
    ])
    (mkSite "sites/prod-news/bitwarden.css" [
      "vault.bitwarden.com"
      "vault.bitwarden.eu"
      "bitwarden.com"
    ])
    (mkSite "sites/prod-news/notion.css" [
      "notion.so"
      "notion.site"
    ])
    (mkSite "sites/prod-news/figma-canva.css" [
      "figma.com"
      "canva.com"
      "excalidraw.com"
    ])
    (mkSite "sites/prod-news/overleaf-math.css" [
      "overleaf.com"
      "desmos.com"
      "geogebra.org"
      "wolframalpha.com"
    ])
    (mkSite "sites/prod-news/pm-cloud.css" [
      "linear.app"
      "atlassian.net"
      "trello.com"
      "asana.com"
      "todoist.com"
      "ticktick.com"
      "console.aws.amazon.com"
      "dash.cloudflare.com"
      "vercel.com"
    ])

    (mkSite "sites/prod-news/amazon.css" [
      "amazon.com"
      "amazon.co.uk"
      "amazon.de"
      "amazon.ca"
      "amazon.co.jp"
    ])
    (mkSite "sites/prod-news/steam.css" [
      "store.steampowered.com"
      "steamcommunity.com"
      "steamdb.info"
      "protondb.com"
    ])
    (mkSite "sites/prod-news/ecommerce.css" [
      "ebay.com"
      "aliexpress.com"
      "etsy.com"
      "newegg.com"
      "bestbuy.com"
      "walmart.com"
      "target.com"
      "ikea.com"
      "shopee.ph"
      "shopee.com"
      "shopee.sg"
      "shopee.co.id"
      "lazada.com.ph"
      "lazada.com"
      "lazada.sg"
    ])
    (mkSite "sites/prod-news/tech-news.css" [
      "arstechnica.com"
      "theverge.com"
      "techcrunch.com"
      "wired.com"
      "lwn.net"
      "phoronix.com"
      "tomshardware.com"
      "anandtech.com"
      "theregister.com"
      "404media.co"
    ])
    (mkSite "sites/prod-news/global-news.css" [
      "reuters.com"
      "apnews.com"
      "bbc.com"
      "bbc.co.uk"
      "nytimes.com"
      "theguardian.com"
      "washingtonpost.com"
      "economist.com"
      "ft.com"
      "bloomberg.com"
      "npr.org"
    ])
    (mkSite "sites/prod-news/browser-stores.css" [
      "chromewebstore.google.com"
      "addons.mozilla.org"
      "greasyfork.org"
      "userstyles.world"
    ])
  ];

  allSiteMatches = builtins.concatMap (s: s.matches) sites;
  curatedMatches = builtins.attrNames (builtins.listToAttrs (map (m: {
    name = m;
    value = null;
  }) allSiteMatches));
in {
  inherit engines sites curatedMatches;
}
