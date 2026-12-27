{
  inputs,
  config,
  ...
}: let
  flakeConfig = config;
in {
  modules.nixos.librewolf = {
    config,
    pkgs,
    lib,
    ...
  }: let
    ff = pkgs.firefox-addons;

    xpiPath = addon: "file://${addon}/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}/${addon.addonId}.xpi";
    forceInstall = install_url: {
      installation_mode = "force_installed";
      inherit install_url;
    };
    lock = Value: {
      inherit Value;
      Status = "locked";
    };
    socialfocusXpi = pkgs.fetchurl {
      url = "https://addons.mozilla.org/firefox/downloads/file/4947601/socialfocus-8.0.xpi";
      hash = "sha256-XpRGk0Ku2MyJDisNmxgIBGg1cP/YZlVE58zeP86CET8=";
    };
    enhancerForYoutubeXpi = pkgs.fetchurl {
      url = "https://addons.mozilla.org/firefox/downloads/file/4933627/enhancer_for_youtube-2.0.136.xpi";
      hash = "sha256-OKBCCATQgiT8ROg4rsQy6UfraIsTAPQj7uy7RNMwN/o=";
    };
  in {
    home-manager.sharedModules = [
      flakeConfig.modules.homeManager.librewolf
    ];

    nixpkgs.overlays = [
      inputs.firefox-addons.overlays.default
      (_final: prev: {
        librewolf = prev.librewolf.override {
          nativeMessagingHosts = [
            prev.tridactyl-native
          ];
        };
      })
    ];

    environment.systemPackages = with pkgs; [
      tridactyl-native
    ];

    environment.etc."librewolf/policies/policies.json".text = builtins.toJSON {
      policies = {
        DisableAppUpdate = true;
        DisableTelemetry = true;
        DisablePocket = true;
        DisableFirefoxStudies = true;
        DisableFeedbackCommands = true;
        OverrideFirstRunPage = "";
        OverridePostUpdatePage = "";

        ExtensionSettings = {
          "uBlock0@raymondhill.net" = forceInstall (xpiPath ff.ublock-origin) // {private_browsing = true;};
          "{446900e4-71c2-419f-a6a7-df9c091e268b}" = forceInstall (xpiPath ff.bitwarden);
          "{c84d89d9-a826-4015-957b-affebd9eb603}" = forceInstall (xpiPath ff.mal-sync);
          "sponsorBlocker@ajay.app" = forceInstall (xpiPath ff.sponsorblock);
          "tridactyl.vim@cmcaine.co.uk" = forceInstall (xpiPath ff.tridactyl);
          "{3c078156-979c-498b-8990-85f7987dd929}" = forceInstall (xpiPath ff.sidebery);
          "addon@darkreader.org" = forceInstall (xpiPath ff.darkreader);
          "enhancerforyoutube@maximerf.addons.mozilla.org" = forceInstall "file://${enhancerForYoutubeXpi}";
          "{26b4f076-089c-4c69-8497-44b7e5c9faef}" = forceInstall "file://${socialfocusXpi}";
          # Bonjourr, the old new tab page: uninstalled.
          "{4f391a9e-8717-4ba6-a5b1-488a34931fcb}".installation_mode = "blocked";
          # Catppuccin Mocha, left over from an old setup; its colours showed
          # through userChrome.css. Firefox's dark theme underneath instead.
          "{7aa7c68a-141f-45c9-a1c6-6e7382debbe1}".installation_mode = "blocked";
          # Stylus: uninstalled.
          "{7a7a4a92-a2a0-41d1-9fd7-1e92480d612d}".installation_mode = "blocked";
        };

        # uBlock keeps settings it was once given; put back its own look.
        "3rdparty".Extensions."uBlock0@raymondhill.net".userSettings = [
          ["uiTheme" "auto"]
          ["uiAccentCustom" "false"]
        ];

        Preferences = lib.mapAttrs (_: lock) {
          "network.trr.mode" = 3;
          "network.trr.uri" = "https://dns.quad9.net/dns-query";
          # Lets the window behind the toolbars, Sidebery, and unloaded tab
          # viewports be translucent (see userChrome.css).
          "browser.tabs.allow_transparent_browser" = true;
          # Gives the Wayland window an alpha channel for toolbar/sidebar/tab glass.
          "widget.transparent-windows" = true;
          # Open files through the desktop portal's picker (GTK's, in the
          # system's Modus Vivendi gtk.css) instead of LibreWolf's own dialog.
          "widget.use-xdg-desktop-portal.file-picker" = 1;
          # LibreWolf's resistFingerprinting lives in user.js below because
          # Policies.sys.mjs's allowedPrefixes silently drops
          # privacy.resistFingerprinting (leaving librewolf.cfg's default true).
          "privacy.fingerprintingProtection" = true;
          "privacy.fingerprintingProtection.overrides" = "-CSSPrefersColorScheme";
          # Strict tracking protection; allow_list.convenience lives in user.js
          # because Policies.sys.mjs rejects privacy.trackingprotection.* as well.
          "browser.contentblocking.category" = "strict";
          # Balanced security hardening: trim cross-origin referrers to origin
          # only, enforce HTTPS-Only, send GPC, guard WebRTC LAN IPs, enable
          # CRLite cert revocation, and stop speculative background fetches.
          "network.http.referer.XOriginTrimmingPolicy" = 2;
          "dom.security.https_only_mode" = true;
          "dom.security.https_only_mode_send_http_background_request" = false;
          "privacy.globalprivacycontrol.enabled" = true;
          "media.peerconnection.ice.default_address_only" = true;
          "media.peerconnection.ice.no_host" = true;
          "network.prefetch-next" = false;
          "network.dns.disablePrefetch" = true;
          "network.predictor.enabled" = false;
          "browser.formfill.enable" = false;
          # Fastfox-style rendering, hardware video decode, memory & network tuning.
          "gfx.webrender.all" = true;
          "media.ffmpeg.vaapi.enabled" = true;
          "media.hardware-video-decoding.enabled" = true;
          "gfx.canvas.accelerated.cache-items" = 4096;
          "gfx.canvas.accelerated.cache-size" = 512;
          "browser.sessionstore.interval" = 60000;
          "browser.tabs.unloadOnLowMemory" = true;
          "network.http.max-connections" = 1800;
          "network.http.max-persistent-connections-per-server" = 10;
          "network.http.pacing.requests.enabled" = false;
          "network.dnsCacheEntries" = 1000;
          "network.dnsCacheExpiration" = 3600;
          "network.ssl_tokens_cache_capacity" = 10240;
          # WebGL is already on; WebGPU too, for 3D and in-browser AI.
          "dom.webgpu.enabled" = true;
          # Dark browser UI and dark built-in pages (0 = dark), whatever the
          # system says; sites already get prefers-color-scheme: dark above.
          "browser.theme.toolbar-theme" = 0;
          "browser.theme.content-theme" = 0;
          # Classic toolbar, not the 157 "Nova" redesign: userChrome.css's glass
          # targets the classic structure (Nova left hyde's bar solid black).
          "browser.theme.nova.enabled" = false;
          "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
          "network.cookie.lifetimePolicy" = 0;
          "ui.systemUsesDarkTheme" = 1;
          "layout.css.prefers-color-scheme.content-override" = 0;
          "browser.in-content.dark-mode" = true;
          "extensions.activeThemeID" = "firefox-compact-dark@mozilla.org";
          # New tabs and new windows open on a blank page.
          "browser.newtabpage.enabled" = false;
          "browser.startup.homepage" = "about:blank";
          "browser.startup.page" = 3;
          "browser.sessionstore.resume_from_crash" = true;
          "browser.sessionstore.max_resumed_crashes" = -1;
          "browser.sessionstore.resuming_after_os_restart" = true;
          # Note: font.*, privacy.resistFingerprinting, security.*, image.*,
          # and content.notify.* live in profiles.default.settings (user.js)
          # below because LibreWolf's Policies.sys.mjs allowedPrefixes silently
          # rejects them.
        };
      };
    };

    environment.etc."firefox/policies/policies.json".source =
      config.environment.etc."librewolf/policies/policies.json".source;
  };

  modules.homeManager.librewolf = {
    lib,
    pkgs,
    ...
  }: let
    # The chrome sheets take their colors from Modus Vivendi and their glass
    # percentage from the shared style.
    m = import ../../appearance/_modus.nix;
    style = import ../../appearance/_style.nix;
    fillCss = file:
      builtins.replaceStrings ["@FONT@" "@MONO_FONT@" "@UI_FONT_PX@" "@GLASS_PERCENT@" "@RADIUS@" "@BG@" "@FG@" "@CARD@" "@BORDER@" "@ACCENT@" "@INACTIVE@" "@SELECTED@" "@HOVER@"] [
        style.sansFont
        style.font
        (toString (builtins.floor (style.uiFontSize * 96 / 72 + 0.5)))
        (toString (builtins.floor (style.opacity * 100)))
        (toString style.radius)
        m.bg-main
        m.fg-main
        m.bg-dim
        m.border
        m.accent
        m.bg-inactive
        m.selected
        # Hover in neutral grey rather than Modus's teal-grey bg-hover.
        m.bg-inactive
      ] (builtins.readFile file);

    fontPrefs = lang: {
      "font.name.sans-serif.${lang}" = style.sansFont;
      "font.name.serif.${lang}" = style.serifFont;
      "font.name.monospace.${lang}" = style.font;
      "font.default.${lang}" = "sans-serif";
      "font.size.variable.${lang}" = style.webFontSize;
      "font.size.monospace.${lang}" = style.webMonoFontSize;
      "font.minimum-size.${lang}" = style.webMinFontSize;
    };

    # Dark Reader's Modus Vivendi Tinted config (detectDarkTheme = false keeps
    # transparent-browser glass intact; shared disabledFor skips gov/edu/bank).
    mkDarkReader = import ../../appearance/_darkreader.nix;
    darkreaderSettings = mkDarkReader {
      inherit m;
      detectDarkTheme = false;
    };

    # Every extension's toolbar button lives in the puzzle-piece menu.
    extensionButtons = [
      "tridactyl_vim_cmcaine_co_uk-browser-action"
      "ublock0_raymondhill_net-browser-action"
      "sponsorblocker_ajay_app-browser-action"
      "enhancerforyoutube_maximerf_addons_mozilla_org-browser-action"
      "addon_darkreader_org-browser-action"
      "_c84d89d9-a826-4015-957b-affebd9eb603_-browser-action"
      "_26b4f076-089c-4c69-8497-44b7e5c9faef_-browser-action"
      "_446900e4-71c2-419f-a6a7-df9c091e268b_-browser-action"
    ];
    sideberyButton = "_3c078156-979c-498b-8990-85f7987dd929_-browser-action";

    # Sidebery, back, forward and reload, the address bar between two
    # springs, downloads and the puzzle piece.
    toolbar = builtins.toJSON {
      placements = {
        nav-bar = [
          sideberyButton
          "back-button"
          "forward-button"
          "stop-reload-button"
          "customizableui-special-spring1"
          "vertical-spacer"
          "urlbar-container"
          "customizableui-special-spring2"
          "downloads-button"
          "unified-extensions-button"
        ];
        unified-extensions-area = extensionButtons;
        widget-overflow-fixed-list = [];
        toolbar-menubar = ["menubar-items"];
        TabsToolbar = [
          "tabbrowser-tabs"
          "new-tab-button"
          "customizableui-special-spring3"
          "alltabs-button"
          "smartwindow-group-tabs-button"
          "ai-window-toggle"
        ];
        vertical-tabs = [];
        PersonalToolbar = ["personal-bookmarks"];
      };
      seen = ["reset-pbm-toolbar-button" "developer-button" "screenshot-button" sideberyButton] ++ extensionButtons;
      dirtyAreaCache = [
        "nav-bar"
        "TabsToolbar"
        "vertical-tabs"
        "toolbar-menubar"
        "PersonalToolbar"
        "unified-extensions-area"
        "widget-overflow-fixed-list"
      ];
      currentVersion = 26;
      newElementCount = 10;
    };
  in {
    home.sessionVariables.BROWSER = lib.getExe pkgs.librewolf;

    xdg.configFile."tridactyl/tridactylrc" = {
      text = ''
        colourscheme modus
      '';
      force = true;
    };
    home.file.".tridactylrc" = {
      text = ''
        colourscheme modus
      '';
      force = true;
    };
    xdg.configFile."tridactyl/themes/modus.css".text = import ./_tridactyl-theme.nix m;

    # Import once in Dark Reader: Settings, Manage settings, Import settings.
    xdg.configFile."darkreader/modus-vivendi-tinted.json".text = darkreaderSettings;

    programs.librewolf = {
      enable = true;
      profiles.default = {
        id = 0;
        name = "default";
        isDefault = true;
        # Extensions are force-installed via NixOS policies.json
        # (ExtensionSettings) so LibreWolf manages and updates .xpi files
        # natively without Home Manager symlink version mismatches.
        # Google by default (@g); Brave stays available via @b.
        search = {
          force = true;
          default = "google";
          privateDefault = "google";
          engines = {
            google = {
              name = "Google";
              urls = [{template = "https://www.google.com/search?q={searchTerms}";}];
              icon = "https://www.google.com/favicon.ico";
              definedAliases = ["@g"];
            };
            brave = {
              name = "Brave";
              urls = [{template = "https://search.brave.com/search?q={searchTerms}";}];
              icon = "https://search.brave.com/favicon.ico";
              definedAliases = ["@b"];
            };
          };
        };
        # Written to user.js so toolbar layout, font prefs, and prefs outside
        # Policies.sys.mjs's allowedPrefixes override librewolf.cfg/prefs.js
        # on every start.
        settings =
          {
            # Must live in user.js (Policies.sys.mjs drops privacy.resistFingerprinting):
            # disables RFP's light-mode lie and canvas spoofing so FPP + Dark Reader work.
            "privacy.resistFingerprinting" = false;
            "privacy.trackingprotection.allow_list.convenience.enabled" = true;
            "security.remote_settings.crlite_filters.enabled" = true;
            "security.pki.crlite_mode" = 2;
            "image.mem.decode_bytes_at_a_time" = 32768;
            "content.notify.interval" = 100000;
            "privacy.clearOnShutdown.cookies" = false;
            "privacy.clearOnShutdown_v2.cookiesAndStorage" = false;
            "privacy.clearOnShutdown.history" = false;
            "browser.uiCustomization.state" = toolbar;
            "browser.display.use_document_fonts" = 1;
          }
          // fontPrefs "x-western"
          // fontPrefs "x-unicode";
        userChrome = fillCss ./userChrome.css;
        userContent = lib.concatStringsSep "\n" [
          (fillCss ./userContent.css)
          (import ./_extensions-css.nix m)
        ];
      };
    };
  };
}
