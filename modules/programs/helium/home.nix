{
  flake.modules.homeManager."helium" = {
    pkgs,
    config,
    lib,
    ...
  }: let
    heliumUnwrapped = pkgs.helium-widevine;
    helium = heliumUnwrapped.overrideAttrs (oldAttrs: {
      postFixup =
        (oldAttrs.postFixup or "")
        + ''
          wrapProgram "$out/bin/helium" \
            --add-flags "--enable-features=WaylandWindowDecorations,HeliumMiddleClickAutoscroll"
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
