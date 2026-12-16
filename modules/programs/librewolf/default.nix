{
  inputs,
  config,
  ...
}: let
  flakeConfig = config;
in {
  flake.modules.nixos.librewolf = {
    config,
    pkgs,
    ...
  }: let
    style = import ../../appearance/_style.nix;
    ff = pkgs.firefox-addons;

    xpiPath = addon: "file://${addon}/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}/${addon.addonId}.xpi";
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
      flakeConfig.flake.modules.homeManager.librewolf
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
          "uBlock0@raymondhill.net" = {
            installation_mode = "force_installed";
            install_url = xpiPath ff.ublock-origin;
            private_browsing = true;
          };
          "{446900e4-71c2-419f-a6a7-df9c091e268b}" = {
            installation_mode = "force_installed";
            install_url = xpiPath ff.bitwarden;
          };
          "{c84d89d9-a826-4015-957b-affebd9eb603}" = {
            installation_mode = "force_installed";
            install_url = xpiPath ff.mal-sync;
          };
          "sponsorBlocker@ajay.app" = {
            installation_mode = "force_installed";
            install_url = xpiPath ff.sponsorblock;
          };
          "tridactyl.vim@cmcaine.co.uk" = {
            installation_mode = "force_installed";
            install_url = xpiPath ff.tridactyl;
          };
          "{3c078156-979c-498b-8990-85f7987dd929}" = {
            installation_mode = "force_installed";
            install_url = xpiPath ff.sidebery;
          };
          "addon@darkreader.org" = {
            installation_mode = "force_installed";
            install_url = xpiPath ff.darkreader;
          };
          "enhancerforyoutube@maximerf.addons.mozilla.org" = {
            installation_mode = "force_installed";
            install_url = "file://${enhancerForYoutubeXpi}";
          };
          "{26b4f076-089c-4c69-8497-44b7e5c9faef}" = {
            installation_mode = "force_installed";
            install_url = "file://${socialfocusXpi}";
          };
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

        Preferences = {
          "network.trr.mode" = {
            Value = 3;
            Status = "locked";
          };
          "network.trr.uri" = {
            Value = "https://dns.quad9.net/dns-query";
            Status = "locked";
          };
          # Lets the window behind the toolbars, Sidebery, and unloaded tab
          # viewports be translucent (see userChrome.css).
          "browser.tabs.allow_transparent_browser" = {
            Value = true;
            Status = "locked";
          };
          # Gives the Wayland window an alpha channel for toolbar/sidebar/tab glass.
          "widget.transparent-windows" = {
            Value = true;
            Status = "locked";
          };
          # Open files through the desktop portal's picker (GTK's, in the
          # system's Modus Vivendi gtk.css) instead of LibreWolf's own dialog.
          "widget.use-xdg-desktop-portal.file-picker" = {
            Value = 1;
            Status = "locked";
          };
          # LibreWolf's resistFingerprinting tells every site the system is in
          # light mode, fakes the time zone and canvas, and breaks logins and
          # web apps. Use Firefox's own lighter fingerprinting protection
          # instead, minus the light-mode lie, so sites see dark mode.
          "privacy.resistFingerprinting" = {
            Value = false;
            Status = "locked";
          };
          "privacy.fingerprintingProtection" = {
            Value = true;
            Status = "locked";
          };
          "privacy.fingerprintingProtection.overrides" = {
            Value = "-CSSPrefersColorScheme";
            Status = "locked";
          };
          # Strict tracking protection while keeping the convenience allowlist so
          # sign-ins, captchas, and embedded players do not silently break.
          "browser.contentblocking.category" = {
            Value = "strict";
            Status = "locked";
          };
          "privacy.trackingprotection.allow_list.convenience.enabled" = {
            Value = true;
            Status = "locked";
          };
          # Balanced security hardening: trim cross-origin referrers to origin
          # only, enforce HTTPS-Only, send GPC, guard WebRTC LAN IPs, enable
          # CRLite cert revocation, and stop speculative background fetches.
          "network.http.referer.XOriginTrimmingPolicy" = {
            Value = 2;
            Status = "locked";
          };
          "dom.security.https_only_mode" = {
            Value = true;
            Status = "locked";
          };
          "dom.security.https_only_mode_send_http_background_request" = {
            Value = false;
            Status = "locked";
          };
          "privacy.globalprivacycontrol.enabled" = {
            Value = true;
            Status = "locked";
          };
          "media.peerconnection.ice.default_address_only" = {
            Value = true;
            Status = "locked";
          };
          "media.peerconnection.ice.no_host" = {
            Value = true;
            Status = "locked";
          };
          "security.remote_settings.crlite_filters.enabled" = {
            Value = true;
            Status = "locked";
          };
          "security.pki.crlite_mode" = {
            Value = 2;
            Status = "locked";
          };
          "network.prefetch-next" = {
            Value = false;
            Status = "locked";
          };
          "network.dns.disablePrefetch" = {
            Value = true;
            Status = "locked";
          };
          "network.predictor.enabled" = {
            Value = false;
            Status = "locked";
          };
          "browser.formfill.enable" = {
            Value = false;
            Status = "locked";
          };
          # Fastfox-style rendering, hardware video decode, memory & network tuning.
          "gfx.webrender.all" = {
            Value = true;
            Status = "locked";
          };
          "media.ffmpeg.vaapi.enabled" = {
            Value = true;
            Status = "locked";
          };
          "media.hardware-video-decoding.enabled" = {
            Value = true;
            Status = "locked";
          };
          "gfx.canvas.accelerated.cache-items" = {
            Value = 4096;
            Status = "locked";
          };
          "gfx.canvas.accelerated.cache-size" = {
            Value = 512;
            Status = "locked";
          };
          "image.mem.decode_bytes_at_a_time" = {
            Value = 32768;
            Status = "locked";
          };
          "browser.sessionstore.interval" = {
            Value = 60000;
            Status = "locked";
          };
          "browser.tabs.unloadOnLowMemory" = {
            Value = true;
            Status = "locked";
          };
          "network.http.max-connections" = {
            Value = 1800;
            Status = "locked";
          };
          "network.http.max-persistent-connections-per-server" = {
            Value = 10;
            Status = "locked";
          };
          "network.http.pacing.requests.enabled" = {
            Value = false;
            Status = "locked";
          };
          "network.dnsCacheEntries" = {
            Value = 1000;
            Status = "locked";
          };
          "network.dnsCacheExpiration" = {
            Value = 3600;
            Status = "locked";
          };
          "network.ssl_tokens_cache_capacity" = {
            Value = 10240;
            Status = "locked";
          };
          "content.notify.interval" = {
            Value = 100000;
            Status = "locked";
          };
          # WebGL is already on; WebGPU too, for 3D and in-browser AI.
          "dom.webgpu.enabled" = {
            Value = true;
            Status = "locked";
          };
          # Dark browser UI and dark built-in pages (0 = dark), whatever the
          # system says; sites already get prefers-color-scheme: dark above.
          "browser.theme.toolbar-theme" = {
            Value = 0;
            Status = "locked";
          };
          "browser.theme.content-theme" = {
            Value = 0;
            Status = "locked";
          };
          # Classic toolbar, not the 157 "Nova" redesign: userChrome.css's glass
          # targets the classic structure (Nova left hyde's bar solid black).
          "browser.theme.nova.enabled" = {
            Value = false;
            Status = "locked";
          };
          "toolkit.legacyUserProfileCustomizations.stylesheets" = {
            Value = true;
            Status = "locked";
          };
          "privacy.clearOnShutdown.cookies" = {
            Value = false;
            Status = "locked";
          };
          "privacy.clearOnShutdown_v2.cookiesAndStorage" = {
            Value = false;
            Status = "locked";
          };
          "privacy.clearOnShutdown.history" = {
            Value = false;
            Status = "locked";
          };
          "network.cookie.lifetimePolicy" = {
            Value = 0;
            Status = "locked";
          };
          "ui.systemUsesDarkTheme" = {
            Value = 1;
            Status = "locked";
          };
          "layout.css.prefers-color-scheme.content-override" = {
            Value = 0;
            Status = "locked";
          };
          "browser.in-content.dark-mode" = {
            Value = true;
            Status = "locked";
          };
          "extensions.activeThemeID" = {
            Value = "firefox-compact-dark@mozilla.org";
            Status = "locked";
          };
          # New tabs and new windows open on a blank page.
          "browser.newtabpage.enabled" = {
            Value = false;
            Status = "locked";
          };
          "browser.startup.homepage" = {
            Value = "about:blank";
            Status = "locked";
          };
          "browser.startup.page" = {
            Value = 3;
            Status = "locked";
          };
          "browser.sessionstore.resume_from_crash" = {
            Value = true;
            Status = "locked";
          };
          "browser.sessionstore.max_resumed_crashes" = {
            Value = -1;
            Status = "locked";
          };
          "browser.sessionstore.resuming_after_os_restart" = {
            Value = true;
            Status = "locked";
          };
          # Note: font.* preferences live in profiles.default.settings (user.js)
          # below because LibreWolf's Enterprise Policy Preferences allowlist
          # (Policies.sys.mjs) silently rejects the font. prefix.
        };
      };
    };

    environment.etc."firefox/policies/policies.json".source =
      config.environment.etc."librewolf/policies/policies.json".source;
  };

  flake.modules.homeManager.librewolf = {
    lib,
    pkgs,
    ...
  }: let
    # The chrome sheets take their colors from Modus Vivendi and their glass
    # percentage from the shared style.
    m = import ../../appearance/_modus.nix;
    style = import ../../appearance/_style.nix;
    fillCss = file:
      builtins.replaceStrings ["@FONT@" "@MONO_FONT@" "@UI_FONT_PX@" "@GLASS_PERCENT@" "@RADIUS@" "@BG@" "@FG@" "@CARD@" "@BORDER@" "@ACCENT@" "@ACTIVE@" "@INACTIVE@" "@SELECTED@" "@HOVER@"] [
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
        m.bg-active
        m.bg-inactive
        m.selected
        # Hover in neutral grey rather than Modus's teal-grey bg-hover.
        m.bg-inactive
      ] (builtins.readFile file);

    # Dark Reader's whole theme with Modus's black and white for sites. An
    # import replaces the whole theme, so the rest are its defaults.
    darkreaderSettings = builtins.toJSON {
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
        lightSchemeBackgroundColor = "#dcdad7";
        lightSchemeTextColor = "#181a1b";
        scrollbarColor = "";
        selectionColor = "auto";
        styleSystemControls = false;
        lightColorScheme = "Default";
        darkColorScheme = "Default";
        immediateModify = false;
      };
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
      "_4f391a9e-8717-4ba6-a5b1-488a34931fcb_-browser-action"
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

    # Clean up stale .xpi.backup / .xpi.hm-backup files left behind when
    # Home Manager previously forced XPI symlinks over auto-updated addons.
    home.activation.librewolfRepairExtensions = lib.hm.dag.entryAfter ["linkGeneration"] ''
      extDir="$HOME/.librewolf/default/extensions"
      if [ -d "$extDir" ]; then
        for bak in "$extDir"/*.xpi.backup; do
          [ -e "$bak" ] || continue
          target="''${bak%.backup}"
          if [ ! -e "$target" ]; then
            $DRY_RUN_CMD mv -f "$bak" "$target"
          else
            $DRY_RUN_CMD rm -f "$bak"
          fi
        done
        for hmbak in "$extDir"/*.xpi.hm-backup; do
          [ -e "$hmbak" ] || continue
          $DRY_RUN_CMD rm -f "$hmbak"
        done
      fi
    '';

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
        # Written to user.js so toolbar layout and font prefs override stale
        # prefs.js values on every start. Font prefs must live here rather than
        # policies.json because Policies.sys.mjs's allowedPrefixes rejects font.*,
        # and Gecko uses font.size.monospace.* (not font.size.fixed.*).
        settings = {
          "browser.uiCustomization.state" = toolbar;
          "browser.display.use_document_fonts" = 1;
          "font.name.sans-serif.x-western" = style.sansFont;
          "font.name.serif.x-western" = style.serifFont;
          "font.name.monospace.x-western" = style.font;
          "font.default.x-western" = "sans-serif";
          "font.size.variable.x-western" = style.webFontSize;
          "font.size.monospace.x-western" = style.webMonoFontSize;
          "font.minimum-size.x-western" = style.webMinFontSize;
          "font.name.sans-serif.x-unicode" = style.sansFont;
          "font.name.serif.x-unicode" = style.serifFont;
          "font.name.monospace.x-unicode" = style.font;
          "font.default.x-unicode" = "sans-serif";
          "font.size.variable.x-unicode" = style.webFontSize;
          "font.size.monospace.x-unicode" = style.webMonoFontSize;
          "font.minimum-size.x-unicode" = style.webMinFontSize;
        };
        userChrome = fillCss ./userChrome.css;
        userContent = lib.concatStringsSep "\n" [
          (fillCss ./userContent.css)
          (import ./_extensions-css.nix m)
        ];
      };
    };
  };
}
