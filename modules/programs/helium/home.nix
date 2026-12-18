{
  flake.modules.homeManager."helium" = {
    pkgs,
    config,
    lib,
    ...
  }: let
    # Minimal unpacked Chromium theme so Helium's frame, tab bar, omnibox, and
    # New Tab Page render exact Modus Vivendi Tinted (#0d0e1c / #1d2235)
    # instead of GTK's purple tint or Chromium's #202124 grey NTP.
    modusTheme = pkgs.writeTextDir "manifest.json" (builtins.toJSON {
      manifest_version = 3;
      name = "Modus Vivendi Tinted";
      version = "1.0";
      theme.colors = {
        frame = [13 14 28];
        frame_inactive = [13 14 28];
        toolbar = [13 14 28];
        ntp_background = [13 14 28];
        tab_background_text = [152 152 152];
        tab_text = [255 255 255];
        bookmark_text = [255 255 255];
        omnibox_background = [29 34 53];
        omnibox_text = [255 255 255];
        ntp_text = [255 255 255];
        ntp_link = [182 160 255];
        toolbar_button_icon = [255 255 255];
        button_background = [29 34 53];
      };
    });
    m = import ../../appearance/_modus.nix;
    mkDarkReader = import ../../appearance/_darkreader.nix;
    heliumUnwrapped = pkgs.helium-widevine;
    helium = heliumUnwrapped.overrideAttrs (oldAttrs: {
      postFixup =
        (oldAttrs.postFixup or "")
        + ''
          wrapProgram "$out/bin/helium" \
            --add-flags "--enable-features=WaylandWindowDecorations,HeliumMiddleClickAutoscroll --load-extension=${modusTheme}"
        '';
    });
    widevine = "${pkgs.widevine-cdm}/share/google/chrome/WidevineCdm";
    heliumDesktop = ["helium.desktop"];
    heliumProfileDir = "${config.xdg.configHome}/net.imput.helium/Default";
    heliumPreferences = "${heliumProfileDir}/Preferences";
    heliumSingletonLock = "${config.xdg.configHome}/net.imput.helium/SingletonLock";
  in {
    home = {
      packages = [helium];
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
    # (custom_chrome_frame = false, keeping Umbriel borderless tiling without
    # redundant CSD min/max/close buttons), no rounded web-content frame, and
    # GTK system theme (system_theme = 1, reading ~/.config/gtk-3.0/gtk.css
    # Modus Vivendi Tinted). These are profile preferences rather than
    # enterprise policies. Converge them during activation, but never rewrite
    # Preferences while the browser owns the profile.
    home.activation.heliumFrameless = lib.hm.dag.entryAfter ["writeBoundary"] ''
      preferences=${lib.escapeShellArg heliumPreferences}
      profileDir=${lib.escapeShellArg heliumProfileDir}
      singletonLock=${lib.escapeShellArg heliumSingletonLock}

      if [ -n "''${DRY_RUN_CMD:-}" ]; then
        echo "Would configure Helium preferences"
      elif [ -e "$singletonLock" ] || [ -L "$singletonLock" ]; then
        echo "warning: Helium is running; close it and activate again to update its preferences" >&2
      else
        ${pkgs.coreutils}/bin/mkdir -p "$profileDir"
        filter='.browser.custom_chrome_frame = false
          | .browser.theme.color_scheme2 = 2
          | .browser.theme.is_grayscale2 = false
          | .browser.theme.follows_system_colors = true
          | .extensions.theme.system_theme = 1
          | .helium.browser.zen_mode = false
          | .helium.browser.rounded_frame = false'
        temporary="$(${pkgs.coreutils}/bin/mktemp "$profileDir/.Preferences.XXXXXX")"
        trap '${pkgs.coreutils}/bin/rm -f "$temporary"' EXIT

        if [ -f "$preferences" ]; then
          ${pkgs.jq}/bin/jq "$filter" "$preferences" > "$temporary"
          ${pkgs.coreutils}/bin/chmod --reference="$preferences" "$temporary"
        else
          ${pkgs.jq}/bin/jq -n "$filter" > "$temporary"
          ${pkgs.coreutils}/bin/chmod 600 "$temporary"
        fi

        if [ -f "$preferences" ] && ${pkgs.diffutils}/bin/cmp -s "$preferences" "$temporary"; then
          ${pkgs.coreutils}/bin/rm -f "$temporary"
        else
          ${pkgs.coreutils}/bin/mv "$temporary" "$preferences"
        fi
        trap - EXIT
      fi
    '';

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
