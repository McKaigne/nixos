{
  flake.modules.nixos."helium" = {...}: {
    # The files Noctalia's theme hook used to write; the color is a plain
    # policy now (BrowserThemeColor below).
    systemd.tmpfiles.settings."10-noctalia-chromium" = {
      "/etc/chromium/policies/managed/helium-theme.json".r = {};
      "/etc/chromium/policies/managed/noctalia-color.json".r = {};
    };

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
        # Let Helium follow the GTK Modus Vivendi Tinted theme (configured via
        # use_system in home.nix) instead of BrowserThemeColor, whose HCT
        # tone-mapping desaturates #0d0e1c into neutral #202020 gray.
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
}
