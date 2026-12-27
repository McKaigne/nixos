{
  modules.homeManager.emacs = {
    config,
    lib,
    pkgs,
    ...
  }: let
    emacs = config.programs.emacs.finalPackage;
    style = import ../../appearance/_style.nix;
    modus = import ../../appearance/_modus.nix;
    orgDir = "${config.home.homeDirectory}/notes";
    ghostelDir = "${config.xdg.dataHome}/emacs/ghostel";
    ghostelModule = (pkgs.emacsPackagesFor pkgs.emacs-pgtk).ghostel.module;
    # Minimal TeX Live environment (scheme-basic + math, quantum circuits,
    # algorithms, biblatex/biber, and dvisvgm/dvipng) for Org previews and AUCTeX.
    geoTexlive = pkgs.texliveBasic.withPackages (ps:
      with ps; [
        dvisvgm
        dvipng
        preview
        standalone
        xetex
        luatex
        latexmk
        amsmath
        amsfonts
        mathtools
        thmtools
        physics
        braket
        qcircuit
        quantikz
        algorithm2e
        algorithms
        biblatex
        biber
        csquotes
        booktabs
        geometry
        hyperref
        cleveref
        fancyhdr
        enumitem
        microtype
        setspace
        siunitx
        listings
        tcolorbox
        xcolor
        wrapfig
        ulem
        capt-of
        collection-fontsrecommended
        collection-latexrecommended
      ]);
    geoSheet = pkgs.writers.writePython3Bin "geo-sheet" {
      libraries = with pkgs.python3Packages; [openpyxl odfpy xlrd];
      doCheck = false;
    } (builtins.readFile ./scripts/geo-sheet.py);
    # Default D2 to the G1 (Modus Minimal) dark palette, rounded thin strokes,
    # and transparent canvas unless the block specifies its own `d2-config'.
    geoD2 = pkgs.writeShellScriptBin "geo-d2" ''
      if [ "$#" -lt 2 ]; then
        exec ${pkgs.d2}/bin/d2 "$@"
      fi
      argc=$#
      flags=("''${@:1:$((argc - 2))}")
      in="''${@:$((argc - 1)):1}"
      out="''${@:$argc:1}"
      if [ -r "$in" ] && [ "$in" != "-" ] && ! ${pkgs.gnugrep}/bin/grep -q 'd2-config' "$in"; then
        tmp=$(${pkgs.coreutils}/bin/mktemp --suffix=.d2)
        trap 'rm -f "$tmp"' EXIT
        cat >"$tmp" <<'EOF'
      vars: {
        d2-config: {
          theme-id: 201
          pad: 14
          theme-overrides: {
            N1: "${modus.fg-main}"
            N2: "${modus.fg-alt}"
            N3: "${modus.fg-dim}"
            N4: "${modus.bg-active}"
            N5: "${modus.bg-inactive}"
            N6: "${modus.bg-dim}"
            N7: "transparent"
            B1: "${modus.blue-warmer}"
            B2: "${modus.blue-warmer}"
            B3: "${modus.bg-dim}"
            B4: "${modus.bg-main}"
            B5: "${modus.bg-main}"
            B6: "${modus.bg-main}"
            AA2: "${modus.cyan-cooler}"
            AA4: "${modus.bg-main}"
            AA5: "${modus.bg-main}"
            AB4: "${modus.bg-main}"
            AB5: "${modus.bg-main}"
          }
        }
      }
      style.fill: transparent
      *.style.border-radius: 6
      *.style.stroke-width: 1
      (* -> *)[*].style.stroke-width: 1
      EOF
        cat "$in" >>"$tmp"
        ${pkgs.d2}/bin/d2 "''${flags[@]}" "$tmp" "$out"
        exit $?
      fi
      exec ${pkgs.d2}/bin/d2 "$@"
    '';
    # Post-process Mermaid SVG <text> nodes with xml:space="preserve" so Emacs's
    # librsvg keeps spaces across split <tspan> elements.
    geoMmdc = pkgs.writeShellScriptBin "geo-mmdc" ''
      ${pkgs.mermaid-cli}/bin/mmdc "$@"
      out=""
      prev=""
      for arg in "$@"; do
        case "$prev" in
          -o|--output)
            out="$arg"
            prev=""
            continue
            ;;
        esac
        case "$arg" in
          --output=*) out="''${arg#*=}" ;;
          -o|--output) prev="$arg" ;;
        esac
      done
      if [ -n "$out" ] && [ -f "$out" ]; then
        case "$out" in
          *.svg)
            ${pkgs.gnused}/bin/sed -i '/xml:space=/!s/<text /<text xml:space="preserve" /g' "$out"
            ;;
        esac
      fi
    '';
    tools = pkgs.buildEnv {
      name = "emacs-tools";
      pathsToLink = ["/bin"];
      paths = with pkgs; [
        git
        fd
        ripgrep
        direnv
        cmark-gfm
        wl-clipboard
        fish-lsp
        mediainfo
        ffmpegthumbnailer
        poppler-utils
        vips
        pandoc
        unzip
        rsync
        d2
        geoD2
        mermaid-cli
        geoMmdc
        geoSheet
        geoTexlive
      ];
    };
    textTypes = [
      "text/plain"
      "text/markdown"
      "text/org"
      "text/x-nix"
      "text/x-csrc"
      "text/x-chdr"
      "text/x-c++src"
      "text/x-c++hdr"
      "text/x-python"
      "text/x-shellscript"
      "application/x-shellscript"
      "text/x-cmake"
      "text/x-makefile"
      "text/x-log"
      "text/csv"
      "application/xml"
      "application/json"
      "application/toml"
      "application/yaml"
      "application/x-yaml"
      "text/x-yaml"
      "text/x-toml"
      "text/x-ini"
      "text/x-tex"
      "text/x-diff"
      "text/x-patch"
      "text/x-readme"
      "text/x-emacs-lisp"
      "text/x-go"
      "text/rust"
      "text/x-rust"
      "text/x-java"
      "text/x-kotlin"
      "text/x-lua"
      "text/x-ruby"
      "application/x-ruby"
      "text/x-perl"
      "application/x-perl"
      "text/x-php"
      "application/x-php"
      "text/x-haskell"
      "text/x-julia"
      "text/x-zig"
      "text/x-odin"
      "text/x-sql"
      "application/sql"
      "text/x-gdscript"
      "application/x-gdscript"
      "text/x-glsl"
      "text/css"
      "text/javascript"
      "application/javascript"
      "text/x-typescript"
      "application/x-typescript"
      "text/x-dockerfile"
      "text/x-meson"
      "application/x-desktop"
      "application/x-zerosize"
    ];
    guard = ''
      if [ -n "''${EMACS_DAEMON_CHILD-}" ] && [ -z "''${INSIDE_EMACS-}" ]; then
        echo "''${0##*/}: run from inside Emacs without a terminal, so it would wait on itself; use M-& or a terminal" >&2
        exit 1
      fi
    '';
    mkWrapper = {
      name,
      directBin,
      directCases,
      ttyCases,
      dropCases ? "",
    }:
      pkgs.writeShellScriptBin name ''
        args=()
        tty=
        for arg in "$@"; do
          case "$arg" in
            ${directCases})
              exec ${emacs}/bin/${directBin} "$@"
              ;;
            ${ttyCases}) tty=1 ;;
            ${lib.optionalString (dropCases != "") "${dropCases}) ;;"}
            *) args+=("$arg") ;;
          esac
        done
        ${guard}
        if [ -n "''${tty-}" ]; then
          # foot's default terminfo only advertises 256 colors (quantizing #1d2235
          # to royal blue); foot-direct enables 24-bit truecolor for TTY Emacs only.
          [ "''${TERM-}" = "foot" ] && export TERM=foot-direct
          exec ${emacs}/bin/emacsclient --tty "''${args[@]}"
        fi
        exec ${emacs}/bin/emacsclient --create-frame "''${args[@]}"
      '';
    launcher = mkWrapper {
      name = "emacs";
      directBin = "emacs";
      directCases = "--batch|-Q|-q|--no-init-file|--daemon*|--fg-daemon*|--version|--help";
      ttyCases = "-nw|--no-window-system";
    };
    client = mkWrapper {
      name = "emacsclient";
      directBin = "emacsclient";
      directCases = "-e|--eval|--eval=*|-V|--version|-H|--help";
      ttyCases = "-t|-nw|--tty";
      dropCases = "-c|--create-frame";
    };
    spellDictionaries = pkgs.runCommand "geo-hunspell" {} ''
      mkdir $out
      ln -s ${pkgs.hunspellDicts.en_US}/share/hunspell/en_US.{aff,dic} $out/
      printf 'SET UTF-8\nWORDCHARS \x27\n\nSFX M Y 1\nSFX M 0 \x27s .\n' > $out/geo.aff
      { wc -l < ${./words.txt}; sed 's|$|/M|' ${./words.txt}; } > $out/geo.dic
    '';
    # Precompile Nix package autoloads once at build time so startup skips
    # scanning ELPA directories (`package-activate-all`, ~248ms -> <5ms).
    packageQuickstart = pkgs.runCommand "geo-package-quickstart" {} ''
      mkdir -p $out
      HOME="$TMPDIR" ${emacs}/bin/emacs -Q --batch --eval '
        (let ((qs "'"$out"'/package-quickstart.el"))
          (require (quote package))
          (setq package-quickstart t
                package-quickstart-file qs
                package-archives nil)
          (package-quickstart-refresh)
          (byte-compile-file qs))'
    '';
    # Byte-compile GeoMacs Lisp modules once at build time while keeping both
    # `.el` and `.elc` in `$out` so cold load reads bytecode and source lookups
    # stay intact. Load `package-quickstart.el` so package macros/autoloads are
    # visible during compilation, and silence cross-file forward-reference and
    # docstring noise while keeping syntax, lexical, arity, and obsolete warnings.
    compiledLisp = pkgs.runCommand "geomacs-lisp-compiled" {} ''
      mkdir -p $out
      cp ${./lisp}/*.el $out/
      chmod u+w $out/*.el
      HOME="$TMPDIR" ${emacs}/bin/emacs --batch \
        -l ${packageQuickstart}/package-quickstart.el \
        --eval '(progn (setq byte-compile-warnings (quote (not free-vars unresolved noruntime docstrings))) (push "'"$out"'" load-path) (push (expand-file-name "themes" data-directory) load-path) (require (quote modus-themes)))' \
        -f batch-byte-compile $out/*.el
    '';
    # Disable HTML foreignObject labels so Emacs's librsvg renders Mermaid SVG
    # text cleanly inline, and theme shapes to G1 Modus Minimal without shadows.
    mermaidConfig = pkgs.writeText "geo-mermaid.json" (builtins.toJSON {
      theme = "base";
      look = "classic";
      htmlLabels = false;
      flowchart = {
        htmlLabels = false;
        curve = "basis";
        nodeSpacing = 36;
        rankSpacing = 44;
        padding = 12;
      };
      themeVariables = {
        darkMode = true;
        background = "transparent";
        fontFamily = "${style.sansFont}, sans-serif";
        fontSize = "13px";
        primaryColor = modus.bg-dim;
        primaryTextColor = modus.fg-main;
        primaryBorderColor = modus.bg-active;
        secondaryColor = modus.bg-inactive;
        secondaryTextColor = modus.fg-main;
        secondaryBorderColor = modus.blue-warmer;
        tertiaryColor = modus.bg-main;
        tertiaryTextColor = modus.fg-alt;
        tertiaryBorderColor = modus.bg-active;
        lineColor = modus.blue-warmer;
        textColor = modus.fg-main;
        mainBkg = modus.bg-dim;
        nodeBorder = modus.bg-active;
        clusterBkg = modus.bg-main;
        clusterBorder = modus.border;
        edgeLabelBackground = modus.bg-main;
        actorBkg = modus.bg-dim;
        actorBorder = modus.bg-active;
        actorTextColor = modus.fg-main;
        signalColor = modus.blue-warmer;
        signalTextColor = modus.fg-main;
      };
      themeCSS = "text, tspan { white-space: pre; } .node rect, .node polygon, .node circle { rx: 6px; ry: 6px; stroke-width: 1.2px; filter: none !important; } .edgePath .path { stroke-width: 1.3px; } * { filter: none !important; }";
    });
  in {
    programs.emacs = {
      enable = true;
      package = pkgs.emacs-pgtk;
      extraPackages = epkgs:
        with epkgs; [
          meow
          meow-tree-sitter
          vertico
          ultra-scroll
          orderless
          consult
          corfu
          cape
          marginalia
          embark
          embark-consult
          consult-dir
          nerd-icons
          nerd-icons-completion
          nerd-icons-corfu
          yasnippet
          yasnippet-snippets
          avy
          ace-window
          better-jumper
          embrace
          expreg
          puni
          goto-last-change
          iedit
          vundo
          undo-fu-session
          wgrep
          helpful
          jinx
          apheleia
          eldoc-box
          sideline
          sideline-flymake
          treesit-fold
          envrc
          magit
          magit-todos
          git-modes
          git-timemachine
          docker
          dape
          diff-hl
          ghostel
          agent-shell
          gptel
          kkp
          dirvish
          pdf-tools
          saveplace-pdf-view
          nov
          csv-mode
          sqlite-mode-extras
          svg-tag-mode
          hl-todo
          rainbow-delimiters
          pulsar
          indent-bars
          spacious-padding
          tabspaces
          ligature
          olivetti
          ox-pandoc
          ox-gfm
          d2-mode
          ob-d2
          mermaid-mode
          ob-mermaid
          ws-butler
          devdocs
          move-text
          org
          org-appear
          org-modern
          org-fragtog
          org-super-agenda
          org-cliplink
          cdlatex
          elfeed
          elfeed-org
          elfeed-tube
          elfeed-tube-mpv
          nix-ts-mode
          markdown-mode
          fish-mode
          templ-ts-mode
          zig-ts-mode
          (trivialBuild {
            pname = "odin-ts-mode";
            version = "0.1.0-unstable-2026-09-21";
            src = pkgs.fetchFromGitHub {
              owner = "Sampie159";
              repo = "odin-ts-mode";
              rev = "6a28b1c35f99b879d288056ce0fcaa15d222ba58";
              hash = "sha256-/Zh1Xn5VknOqeKs7HTkMXS8sCq9NjZ56CtfKVWC8nyc=";
            };
            # Fix upstream paren bug where `(list ...)` and `(sentence ...)` sit outside
            # the `(odin ...)` entry in `odin-ts-mode--thing-settings`.
            postPatch = ''
              substituteInPlace odin-ts-mode.el \
                --replace-fail \
                  '                                  "(" ")" ",")))))))' \
                  '                                  "(" ")" ","))))))' \
                --replace-fail \
                  '                       "clause"))))' \
                  '                       "clause")))))'
            '';
          })
          sly
          sly-asdf
          inf-ruby
          rspec-mode
          minitest
          rake
          projectile-rails
          web-mode
          cargo-mode
          (treesit-grammars.with-grammars (g:
            with g; [
              tree-sitter-c
              tree-sitter-cpp
              tree-sitter-rust
              tree-sitter-python
              tree-sitter-go
              tree-sitter-gomod
              tree-sitter-zig
              tree-sitter-odin
              tree-sitter-ruby
              tree-sitter-templ
              tree-sitter-html
              tree-sitter-css
              tree-sitter-scss
              tree-sitter-embedded-template
              tree-sitter-javascript
              tree-sitter-typescript
              tree-sitter-tsx
              tree-sitter-jsdoc
              tree-sitter-elisp
              tree-sitter-commonlisp
              tree-sitter-nix
              tree-sitter-bash
              tree-sitter-yaml
              tree-sitter-toml
              tree-sitter-json
              tree-sitter-cmake
              tree-sitter-dockerfile
            ]))
        ];
    };

    services.emacs = {
      enable = true;
      package = emacs;
      startWithUserSession = "graphical";
      socketActivation.enable = true;
    };

    home.packages = [
      pkgs.ghostty.terminfo
      (lib.hiPrio launcher)
      (lib.hiPrio client)
      tools
    ];

    xdg.desktopEntries = {
      emacs = {
        name = "GeoMacs";
        genericName = "Text Editor";
        exec = "${lib.getExe launcher} %F";
        icon = "emacs";
        categories = ["Development" "TextEditor"];
        mimeType = textTypes;
      };
      emacsclient = {
        name = "GeoMacs (Client)";
        exec = "${lib.getExe launcher} %F";
        noDisplay = true;
      };
      emacs-mail = {
        name = "GeoMacs (Mail)";
        exec = "${lib.getExe launcher} %u";
        noDisplay = true;
      };
      emacsclient-mail = {
        name = "GeoMacs (Mail, Client)";
        exec = "${lib.getExe launcher} %u";
        noDisplay = true;
      };
    };
    xdg.mimeApps.defaultApplications = lib.genAttrs textTypes (_: "emacs.desktop");

    xdg.dataFile = {
      "emacs/ghostel/ghostel-module.so".source = "${ghostelModule}/ghostel-module.so";
      "emacs/ghostel/ghostel-module.version".source = "${ghostelModule}/ghostel-module.version";
    };

    xdg.configFile = {
      "enchant/hunspell".source = spellDictionaries;
      "emacs/init.el" = {
        source = ./init.el;
        force = true;
      };
      "emacs/early-init.el" = {
        source = ./early-init.el;
        force = true;
      };
      "emacs/lisp" = {
        source = compiledLisp;
        recursive = true;
        force = true;
      };
      "emacs/snippets" = {
        source = ./snippets;
        recursive = true;
        force = true;
      };
      "emacs/paths.el".text = ''
        ;;; paths.el -*- lexical-binding: t -*-
        (defvar geo-tools-directory "${tools}/bin")
        (defvar geo-config-source "/etc/nixos/modules/programs/emacs/")
        (defvar geo-keybindings-file "/etc/nixos/modules/programs/emacs/org/keybindings.org")
        (defvar geo-org-directory "${orgDir}/")
        (defvar geo-ghostel-module-directory "${ghostelDir}/")
        (defvar geo-font "${style.font}")
        (defvar geo-font-size ${toString style.fontSize})
        (defvar geo-bold-font "${style.boldFont}")
        (defvar geo-italic-font "${style.italicFont}")
        (defvar geo-bold-italic-font "${style.boldItalicFont}")
        (defvar geo-icon-font "${style.iconFont}")
        (defvar geo-glass ${toString (builtins.floor (style.opacity * 100))})
        (defvar geo-package-quickstart-file "${packageQuickstart}/package-quickstart.el")
        (defvar geo-mermaid-config-file "${mermaidConfig}")
      '';
    };

    home.activation.seedEmacsOrg = lib.hm.dag.entryAfter ["writeBoundary"] ''
      orgDir=${lib.escapeShellArg orgDir}
      if [ -z "''${DRY_RUN_CMD:-}" ]; then
        mkdir -p "$orgDir/files"
        # Seed starter files only when absent so user edits and Syncthing state are never overwritten.
        if [ ! -e "$orgDir/gtd.org" ]; then
          cat > "$orgDir/gtd.org" <<'EOF'
      #+title: GTD

      * Inbox
      :PROPERTIES:
      :CATEGORY: inbox
      :END:

      * Next
      :PROPERTIES:
      :CATEGORY: next
      :END:

      * Projects
      :PROPERTIES:
      :CATEGORY: projects
      :END:

      * Waiting
      :PROPERTIES:
      :CATEGORY: waiting
      :END:

      * Tickler
      :PROPERTIES:
      :CATEGORY: tickler
      :END:

      * Someday :someday:
      :PROPERTIES:
      :CATEGORY: someday
      :END:
      EOF
        fi
        if [ ! -e "$orgDir/elfeed.org" ]; then
          install -m 644 ${./org/elfeed.org} "$orgDir/elfeed.org"
        fi
      fi
    '';
  };
}
