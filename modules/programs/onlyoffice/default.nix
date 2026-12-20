{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.nixos.onlyoffice = {pkgs, lib, ...}: let
    orig = pkgs.onlyoffice-desktopeditors.derivation;

    # OnlyOffice 10.0.0 has two bugs in its web-apps editor initialization that
    # make custom dark themes fall back to #404040/#2a2a2a on initial load:
    # 1. desktopinit (inlined in each editor's index.html) looks up
    #    `map_themes[theme.id]`, but `RendererProcessVariable.localthemes` is an
    #    Array of theme objects (`[{id, colors, ...}]`), so `window.uitheme.colors`
    #    is left undefined.
    # 2. themeinit (also inlined) injects `.theme-<id> { ... }` (specificity 0,1,0)
    #    *before* app.css loads `:root .theme-type-dark { ... }` (specificity 0,2,0).
    # Patching the lookup to `.find(...)` and raising the injected selector to
    # `:root:root .` (0,3,0) makes Modus Vivendi Tinted win from frame 0 without
    # rebuilding the upstream .deb (only DesktopEditors, editors_helper, and the
    # patched HTML/JS files are copied; ~300 MB of libs/resources stay symlinked).
    patchedOrig = pkgs.stdenv.mkDerivation {
      pname = "${orig.pname}-modus-patched";
      inherit (orig) version buildInputs;
      dontUnpack = true;
      dontWrapQtApps = true;
      dontPatchELF = true;
      dontStrip = true;
      nativeBuildInputs = [pkgs.makeWrapper pkgs.wrapGAppsHook3];

      installPhase = ''
        runHook preInstall
        mkdir -p $out/bin $out/lib $out/share/desktopeditors/editors/web-apps

        ln -s ${orig}/share/icons $out/share/icons
        ln -s ${orig}/share/applications $out/share/applications
        if [ -d ${orig}/share/fish ]; then ln -s ${orig}/share/fish $out/share/fish; fi

        for item in ${orig}/share/desktopeditors/*; do
          base=$(basename "$item")
          case "$base" in
            DesktopEditors|editors_helper)
              cp -p "$item" "$out/share/desktopeditors/$base"
              ;;
            editors)
              ;;
            *)
              ln -s "$item" "$out/share/desktopeditors/$base"
              ;;
          esac
        done

        for item in ${orig}/share/desktopeditors/editors/*; do
          base=$(basename "$item")
          [ "$base" = "web-apps" ] || ln -s "$item" "$out/share/desktopeditors/editors/$base"
        done

        for item in ${orig}/share/desktopeditors/editors/web-apps/*; do
          base=$(basename "$item")
          [ "$base" = "apps" ] || ln -s "$item" "$out/share/desktopeditors/editors/web-apps/$base"
        done

        cp -rs ${orig}/share/desktopeditors/editors/web-apps/apps $out/share/desktopeditors/editors/web-apps/apps
        chmod -R u+w $out/share/desktopeditors/editors/web-apps/apps

        for rel in \
          documenteditor/main/index.html \
          documenteditor/forms/index.html \
          spreadsheeteditor/main/index.html \
          spreadsheeteditor/main/index_internal.html \
          presentationeditor/main/index.html \
          pdfeditor/main/index.html \
          visioeditor/main/index.html \
          common/index.html \
          common/main/lib/util/themeinit.js \
          common/main/lib/util/desktopinit.js; do
          f="$out/share/desktopeditors/editors/web-apps/apps/$rel"
          rm "$f"
          cp "${orig}/share/desktopeditors/editors/web-apps/apps/$rel" "$f"
          chmod u+w "$f"
          substituteInPlace "$f" \
            --replace-quiet 'inject_style_tag("."+objtheme.id+"{"' 'inject_style_tag(":root:root ."+objtheme.id+"{"' \
            --replace-quiet "inject_style_tag('.' + objtheme.id + '{'" "inject_style_tag(':root:root .' + objtheme.id + '{'" \
            --replace-quiet 'if(map_themes&&map_themes[theme.id]){window.uitheme.colors=map_themes[theme.id].colors}' 'const _mt=Array.isArray(map_themes)?map_themes.find(t=>t&&t.id===theme.id):map_themes&&map_themes[theme.id];if(_mt){window.uitheme.colors=_mt.colors}' \
            --replace-quiet 'if ( map_themes && map_themes[theme.id] ) {' 'const _mt = Array.isArray(map_themes) ? map_themes.find(function(t){ return t && t.id === theme.id; }) : (map_themes && map_themes[theme.id]); if ( _mt ) {' \
            --replace-quiet 'window.uitheme.colors = map_themes[theme.id].colors;' 'window.uitheme.colors = _mt.colors;'
          if [ "$rel" != "common/main/lib/util/desktopinit.js" ]; then
            grep -q ':root:root \.' "$f" || { echo "Failed to patch CSS specificity in $rel" >&2; exit 1; }
          fi
          if [ "$rel" != "common/index.html" ] && [ "$rel" != "common/main/lib/util/themeinit.js" ]; then
            grep -q '_mt' "$f" || { echo "Failed to patch localthemes lookup in $rel" >&2; exit 1; }
          fi
        done

        themesJs="$out/share/desktopeditors/editors/web-apps/apps/common/main/lib/controller/Themes.js"
        rm "$themesJs"
        cp "${orig}/share/desktopeditors/editors/web-apps/apps/common/main/lib/controller/Themes.js" "$themesJs"
        chmod u+w "$themesJs"
        substituteInPlace "$themesJs" \
          --replace-fail "var _css_array = [':root .', id, '{'];" "var _css_array = [':root:root .', id, '{'];"

        cp "${orig}/bin/.onlyoffice-desktopeditors-wrapped" "$out/bin/onlyoffice-desktopeditors"
        chmod +x "$out/bin/onlyoffice-desktopeditors"
        substituteInPlace "$out/bin/onlyoffice-desktopeditors" \
          --replace-fail "${orig}/share/desktopeditors" "$out/share/desktopeditors"
        ln -s "$out/share/desktopeditors/DesktopEditors" "$out/bin/.DesktopEditors-wrapped"
        ln -s "onlyoffice-desktopeditors" "$out/bin/desktopeditors"

        runHook postInstall
      '';

      preFixup = let
        runtimeLibs = lib.makeLibraryPath [
          pkgs.curl
          pkgs.glibc
          pkgs.gcc-unwrapped.lib
          pkgs.libudev0-shim
          pkgs.pulseaudio
        ];
      in ''
        gappsWrapperArgs+=(
          --prefix LD_LIBRARY_PATH : "${runtimeLibs}" \
          --set QT_XKB_CONFIG_ROOT "${pkgs.xkeyboard_config}/share/X11/xkb" \
          --set QTCOMPOSE "${pkgs.libx11.out}/share/X11/locale" \
          --set QT_QPA_PLATFORM "xcb"
        )
      '';
    };

    fonts = pkgs.symlinkJoin {
      name = "onlyoffice-fonts";
      paths = [pkgs.noto-fonts-cjk-sans];
    };

    fontsDir = pkgs.runCommand "onlyoffice-fonts-dir" {} ''
      font_regexp='.*\.\(ttf\|ttc\|otf\)?'
      mkdir -p $out
      find ${fonts} -type l -iregex "$font_regexp" -print0 | while IFS= read -r -d "" file; do
        cp -L --update=none "$file" $out/
      done
    '';

    patchedOnlyoffice = pkgs.buildFHSEnv {
      inherit (patchedOrig) version;
      pname = "onlyoffice-desktopeditors";
      targetPkgs = pkgs': [
        pkgs'.curl
        patchedOrig
        pkgs'.libGL
      ];
      runScript = "/bin/onlyoffice-desktopeditors";
      extraBuildCommands = ''
        mkdir -p $out/usr/share
        ln -s ${fontsDir} $out/usr/share/fonts
      '';
      extraInstallCommands = ''
        mkdir -p $out/share
        ln -s ${patchedOrig}/share/icons $out/share
        cp -rL ${patchedOrig}/share/applications $out/share
        chmod -R u+w $out/share/applications
        substituteInPlace $out/share/applications/onlyoffice-desktopeditors.desktop \
          --replace-fail "/usr/bin/onlyoffice-desktopeditors" "$out/bin/onlyoffice-desktopeditors"
      '';
    };
  in {
    home-manager.sharedModules = [
      flakeConfig.flake.modules.homeManager.onlyoffice
    ];
    environment.systemPackages = [patchedOnlyoffice];
  };

  # The interface in Modus Vivendi Tinted: the theme sits in OnlyOffice's own themes
  # folder, which it reads at startup, and UITheme names that file (a local
  # theme is selected by file, not id). titlebar=system drops OnlyOffice's own
  # window buttons; Umbriel draws no title bar, so the window has none.
  flake.modules.homeManager.onlyoffice = {lib, ...}: let
    m = import ../../appearance/_modus.nix;
    roles = {
      primary = m.accent;
      on_primary = m.on-accent;
      tertiary = m.accent3;
      on_tertiary = m.on-accent;
      error = m.red;
      surface = m.bg-main;
      surface_container_lowest = m.bg-main;
      surface_container_low = m.bg-dim;
      surface_container = m.bg-dim;
      surface_container_high = m.bg-inactive;
      surface_container_highest = m.bg-active;
      on_surface = m.fg-main;
      on_surface_variant = m.fg-dim;
      outline = m.border;
      outline_variant = m.bg-inactive;
      selected = m.selected;
      on_selected = m.on-selected;
      hover = m.hover;
      bg_region = m.bg-region;
      fg_alt = m.fg-alt;
      terminal_normal_red = m.red;
      terminal_normal_green = m.green;
      terminal_normal_yellow = m.yellow;
      terminal_normal_blue = m.blue;
      terminal_bright_red = m.red-intense;
      terminal_bright_green = m.green-intense;
      terminal_bright_yellow = m.yellow-intense;
      terminal_bright_blue = m.blue-intense;
    };
    alphas = ["0.03" "0.08" "0.14" "0.4" "0.6" "0.7" "0.85" "0.95"];
    fills =
      lib.concatLists (lib.mapAttrsToList (role: color:
        [
          {
            from = "{{colors.${role}.default.hex}}";
            to = color;
          }
        ]
        ++ map (a: {
          from = "{{colors.${role}.default.rgba | set_alpha: ${a}}}";
          to = m.rgba color a;
        })
        alphas)
      roles);
    theme =
      builtins.replaceStrings (map (f: f.from) fills) (map (f: f.to) fills)
      (builtins.readFile ./uitheme.json);
  in {
    xdg.configFile."onlyoffice/DesktopEditors.conf" = {
      text = ''
        [General]
        UITheme=modus-vivendi-tinted.json
        titlebar=system
      '';
      force = true;
    };

    xdg.dataFile."onlyoffice/desktopeditors/uithemes/modus-vivendi-tinted.json".text =
      assert lib.assertMsg (!lib.hasInfix "{{" theme) "uitheme.json has an unfilled color";
        theme;
  };
}
