{
  inputs,
  config,
  ...
}: let
  flakeConfig = config;
in {
  modules.nixos.helium = {
    home-manager.sharedModules = [flakeConfig.modules.homeManager.helium];
    nixpkgs.overlays = [
      (final: _: {
        helium-widevine = inputs.helium.packages.${final.stdenv.hostPlatform.system}.helium-widevine;
      })
    ];

    programs.chromium = {
      # Helium reads Chromium's Linux enterprise-policy directory. Bare extension
      # IDs make Helium route installation and updates through its extension proxy.
      enable = true;

      defaultSearchProviderEnabled = true;
      defaultSearchProviderSearchURL = "https://www.google.com/search?q={searchTerms}";

      # Kept barebones: Helium ships uBlock Origin built in, and Dark Reader
      # (configured with detectDarkTheme = true via darkreader/modus-vivendi-tinted-helium.json)
      # provides Modus #0d0e1c fallback for light-only sites while native dark sites stay native.
      extensions = [
        "eimadpbcbfnmbkopoojfekhnkhdbieeh" # Dark Reader
      ];

      extraOpts = {
        HomepageIsNewTabPage = true;
        RestoreOnStartup = 1;
        # Nothing typed in the address bar leaves the machine before Enter.
        SearchSuggestEnabled = false;
        # Harden WebRTC IP leakage, enforce Quad9 DoH, and disable built-in
        # credential/autofill storage (Bitwarden is used instead).
        WebRtcIPHandling = "disable_non_proxied_udp";
        DnsOverHttpsMode = "secure";
        DnsOverHttpsTemplates = "https://dns.quad9.net/dns-query";
        PasswordManagerEnabled = false;
        AutofillAddressEnabled = false;
        AutofillCreditCardEnabled = false;
        DefaultSearchProviderName = "Google";
        DefaultSearchProviderKeyword = "google";

        SiteSearchSettings = [
          {
            name = "Brave";
            shortcut = "b";
            url = "https://search.brave.com/search?q={searchTerms}";
            featured = true;
          }
          {
            name = "SearxNG";
            shortcut = "searx";
            url = "https://searx.org/search?q={searchTerms}";
            featured = true;
          }
          {
            name = "Nix packages";
            shortcut = "np";
            url = "https://search.nixos.org/packages?type=packages&query={searchTerms}";
            featured = true;
          }
          {
            name = "NixOS Wiki";
            shortcut = "nw";
            url = "https://nixos.wiki/index.php?search={searchTerms}";
          }
          {
            name = "DuckDuckGo";
            shortcut = "ddg";
            url = "https://duckduckgo.com/?q={searchTerms}";
          }
        ];
      };
    };
  };

  modules.homeManager.helium = {
    pkgs,
    config,
    lib,
    ...
  }: let
    m = import ../../appearance/_modus.nix;
    mkDarkReader = import ../../appearance/_darkreader.nix;
    converge = import ../../lib/_converge.nix {inherit pkgs lib;};

    # Minimal unpacked Chromium theme so Helium's frame, tab bar, omnibox, and
    # New Tab Page render exact Modus Vivendi Tinted (#0d0e1c / #1d2235)
    # instead of GTK's purple tint or Chromium's #202124 grey NTP.
    modusTheme = pkgs.writeTextDir "manifest.json" (builtins.toJSON {
      manifest_version = 3;
      name = "Modus Vivendi Tinted";
      version = "1.0";
      theme.colors = {
        frame = m.rgbList m.bg-main;
        frame_inactive = m.rgbList m.bg-main;
        toolbar = m.rgbList m.bg-main;
        ntp_background = m.rgbList m.bg-main;
        tab_background_text = m.rgbList m.fg-dim;
        tab_text = m.rgbList m.fg-main;
        bookmark_text = m.rgbList m.fg-main;
        omnibox_background = m.rgbList m.bg-dim;
        omnibox_text = m.rgbList m.fg-main;
        ntp_text = m.rgbList m.fg-main;
        ntp_link = m.rgbList m.accent;
        toolbar_button_icon = m.rgbList m.fg-main;
        button_background = m.rgbList m.bg-dim;
      };
    });

    helium = pkgs.helium-widevine.overrideAttrs (oldAttrs: {
      postFixup =
        (oldAttrs.postFixup or "")
        + ''
          wrapProgram "$out/bin/helium" \
            --add-flags "--enable-features=WaylandWindowDecorations,HeliumMiddleClickAutoscroll --load-extension=${modusTheme}"
        '';
    });

    # Shared borderless dark Modus prefs for both normal Helium and quicksearch.
    prefs = {
      browser = {
        custom_chrome_frame = false;
        theme = {
          color_scheme2 = 2;
          is_grayscale2 = false;
          follows_system_colors = true;
        };
      };
      extensions.theme.system_theme = 1;
      helium.browser = {
        zen_mode = false;
        rounded_frame = false;
      };
    };

    prefsJqFilter = ''
      .browser.custom_chrome_frame = false
      | .browser.theme.color_scheme2 = 2
      | .browser.theme.is_grayscale2 = false
      | .browser.theme.follows_system_colors = true
      | .extensions.theme.system_theme = 1
      | .helium.browser.zen_mode = false
      | .helium.browser.rounded_frame = false
    '';

    quicksearchPrefs = pkgs.writeText "helium-quicksearch-prefs.json" (builtins.toJSON prefs);

    heliumQuicksearch = pkgs.writeShellApplication {
      name = "helium-quicksearch";
      runtimeInputs = [pkgs.coreutils];
      text = ''
        profile_dir="''${XDG_RUNTIME_DIR:-/tmp}/helium-quicksearch"
        mkdir -p "$profile_dir/Default"
        if [ ! -f "$profile_dir/Default/Preferences" ]; then
          cp ${quicksearchPrefs} "$profile_dir/Default/Preferences"
          chmod 600 "$profile_dir/Default/Preferences"
        fi
        exec ${lib.getExe helium} \
          --user-data-dir="$profile_dir" \
          --class=helium-quicksearch \
          --incognito \
          --new-window \
          --no-first-run \
          --no-default-browser-check \
          "$@"
      '';
    };

    widevine = "${pkgs.widevine-cdm}/share/google/chrome/WidevineCdm";
    heliumDesktop = ["helium.desktop"];
    heliumPreferences = "${config.xdg.configHome}/net.imput.helium/Default/Preferences";
    heliumSingletonLock = "${config.xdg.configHome}/net.imput.helium/SingletonLock";
  in {
    home = {
      packages = [helium heliumQuicksearch];
      # LibreWolf is the default browser; Helium stays available.
      sessionVariables.BROWSER = lib.mkDefault (lib.getExe helium);
    };

    xdg.configFile."net.imput.helium/WidevineCdm/latest-component-updated-widevine-cdm".text =
      builtins.toJSON {Path = widevine;};

    # Import once in Helium Dark Reader: Settings, Manage settings, Import settings.
    xdg.configFile."darkreader/modus-vivendi-tinted-helium.json".text = mkDarkReader {
      inherit m;
      detectDarkTheme = true;
    };

    # Non-frameless (zen_mode = false) with no Chromium-drawn window frame
    # (keeping Umbriel borderless tiling without redundant CSD buttons), no
    # rounded web-content frame, and GTK system theme.
    home.activation.heliumFrameless = lib.hm.dag.entryAfter ["writeBoundary"] (
      converge.json {
        path = heliumPreferences;
        jqFilter = prefsJqFilter;
        lockFile = heliumSingletonLock;
        mode = "600";
        label = "Helium preferences";
      }
    );

    xdg.mimeApps = {
      enable = true;
      defaultApplicationPackages = [helium];

      defaultApplications = {
        "application/vnd.mozilla.xul+xml" = heliumDesktop;
        "x-scheme-handler/about" = heliumDesktop;
        "x-scheme-handler/unknown" = heliumDesktop;
      };
    };
  };
}
