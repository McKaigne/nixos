{
  flake.modules.homeManager.emacs = {
    config,
    lib,
    pkgs,
    ...
  }: let
    emacs = config.programs.emacs.finalPackage;
    style = import ../../appearance/_style.nix;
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
    } ''
      import argparse
      import csv
      import datetime
      import os
      import sys


      def clean_cell(val):
          if val is None:
              return ""
          if isinstance(val, datetime.datetime):
              s = val.isoformat(sep=" ")
          elif isinstance(val, datetime.date):
              s = val.isoformat()
          elif isinstance(val, bool):
              s = "TRUE" if val else "FALSE"
          else:
              s = str(val)
          return s.replace("\r\n", " ").replace("\r", " ").replace("\n", " ")


      def trim_table(rows):
          while rows and not any(c != "" for c in rows[-1]):
              rows.pop()
          max_col = max((i + 1 for r in rows for i, c in enumerate(r) if c != ""), default=0)
          return [r[:max_col] for r in rows]


      def read_openpyxl(path, sheet_name=None, list_only=False):
          import openpyxl

          wb = openpyxl.load_workbook(path, read_only=True, data_only=True)
          try:
              names = list(wb.sheetnames)
              if list_only:
                  return names, []
              target = sheet_name or (names[0] if names else None)
              if target not in names:
                  raise ValueError(f"Unknown sheet: {target}")
              ws = wb[target]
              rows = []
              for raw_row in ws.iter_rows(values_only=True):
                  cleaned = [clean_cell(v) for v in raw_row]
                  while cleaned and cleaned[-1] == "":
                      cleaned.pop()
                  rows.append(cleaned)
              return names, trim_table(rows)
          finally:
              wb.close()


      def read_xlrd(path, sheet_name=None, list_only=False):
          import xlrd

          wb = xlrd.open_workbook(path)
          names = wb.sheet_names()
          if list_only:
              return names, []
          target = sheet_name or (names[0] if names else None)
          if target not in names:
              raise ValueError(f"Unknown sheet: {target}")
          sh = wb.sheet_by_name(target)
          rows = []
          for r in range(sh.nrows):
              row = []
              for c in range(sh.ncols):
                  ctype = sh.cell_type(r, c)
                  val = sh.cell_value(r, c)
                  if ctype == xlrd.XL_CELL_EMPTY:
                      row.append("")
                  elif ctype == xlrd.XL_CELL_DATE:
                      row.append(clean_cell(xlrd.xldate_as_datetime(val, wb.datemode)))
                  elif ctype == xlrd.XL_CELL_BOOLEAN:
                      row.append("TRUE" if val else "FALSE")
                  elif ctype == xlrd.XL_CELL_NUMBER and isinstance(val, float) and val.is_integer():
                      row.append(str(int(val)))
                  else:
                      row.append(clean_cell(val))
              rows.append(row)
          return names, trim_table(rows)


      def read_odf(path, sheet_name=None, list_only=False):
          from odf import teletype
          from odf.opendocument import load
          from odf.table import Table, TableCell, TableRow
          from odf.text import P

          doc = load(path)
          tables = doc.spreadsheet.getElementsByType(Table)
          names = [t.getAttribute("name") or f"Sheet{i + 1}" for i, t in enumerate(tables)]
          if list_only:
              return names, []
          target = sheet_name or (names[0] if names else None)
          if target not in names:
              raise ValueError(f"Unknown sheet: {target}")
          table = tables[names.index(target)]
          rows = []
          pending_empty_rows = 0
          for row_el in table.getElementsByType(TableRow):
              repeat_rows = int(row_el.getAttribute("numberrowsrepeated") or 1)
              row_vals = []
              pending_empty_cols = 0
              for child in row_el.childNodes:
                  if getattr(child, "qname", None) != TableCell().qname:
                      continue
                  repeat_cols = int(child.getAttribute("numbercolumnsrepeated") or 1)
                  paras = child.getElementsByType(P)
                  if paras:
                      text = " ".join(teletype.extractText(p) for p in paras)
                  else:
                      text = teletype.extractText(child)
                  if text == "" and child.getAttribute("valuetype") in ("date", "time"):
                      text = child.getAttribute("datevalue") or child.getAttribute("timevalue") or ""
                  val = clean_cell(text)
                  if val == "":
                      pending_empty_cols += repeat_cols
                  else:
                      if pending_empty_cols:
                          row_vals.extend([""] * pending_empty_cols)
                          pending_empty_cols = 0
                      row_vals.extend([val] * repeat_cols)
              if row_vals:
                  if pending_empty_rows:
                      rows.extend([[] for _ in range(pending_empty_rows)])
                      pending_empty_rows = 0
                  for _ in range(repeat_rows):
                      rows.append(list(row_vals))
              else:
                  pending_empty_rows += repeat_rows
          return names, trim_table(rows)


      def main():
          sys.stdout.reconfigure(encoding="utf-8")
          parser = argparse.ArgumentParser(description="Convert spreadsheet sheets to CSV.")
          parser.add_argument("--list", action="store_true", help="Print sheet names")
          parser.add_argument("--sheet", help="Sheet name to export (default: first)")
          parser.add_argument("file", help="Path to .xlsx/.xlsm/.xls/.ods file")
          args = parser.parse_args()

          ext = os.path.splitext(args.file)[1].lower()
          try:
              if ext in (".xlsx", ".xlsm", ".xltx", ".xltm"):
                  names, rows = read_openpyxl(args.file, args.sheet, args.list)
              elif ext == ".xls":
                  names, rows = read_xlrd(args.file, args.sheet, args.list)
              elif ext == ".ods":
                  names, rows = read_odf(args.file, args.sheet, args.list)
              else:
                  raise ValueError(f"Unsupported spreadsheet extension: {ext}")
          except Exception as exc:
              print(f"geo-sheet: {exc}", file=sys.stderr)
              sys.exit(1)

          if args.list:
              for name in names:
                  print(name)
              return

          writer = csv.writer(sys.stdout, lineterminator="\n")
          for row in rows:
              writer.writerow(row)


      if __name__ == "__main__":
          main()
    '';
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
            N1: "#e8ecff"
            N2: "#c6daff"
            N3: "#989898"
            N4: "#4a4f69"
            N5: "#2b3045"
            N6: "#171a2b"
            N7: "transparent"
            B1: "#79a8ff"
            B2: "#79a8ff"
            B3: "#1d2235"
            B4: "#171a2b"
            B5: "#171a2b"
            B6: "#171a2b"
            AA2: "#6ae4b9"
            AA4: "#171a2b"
            AA5: "#171a2b"
            AB4: "#171a2b"
            AB5: "#171a2b"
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
        harper
        wordnet
        pandoc
        unzip
        rsync
        d2
        geoD2
        mermaid-cli
        geoMmdc
        geoSheet
        typst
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
    launcher = pkgs.writeShellScriptBin "emacs" ''
      args=()
      tty=
      for arg in "$@"; do
        case "$arg" in
          --batch|-Q|-q|--no-init-file|--daemon*|--fg-daemon*|--version|--help)
            exec ${emacs}/bin/emacs "$@"
            ;;
          -nw|--no-window-system) tty=1 ;;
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
    client = pkgs.writeShellScriptBin "emacsclient" ''
      args=()
      tty=
      for arg in "$@"; do
        case "$arg" in
          -e|--eval|--eval=*|-V|--version|-H|--help)
            exec ${emacs}/bin/emacsclient "$@"
            ;;
          -t|-nw|--tty) tty=1 ;;
          -c|--create-frame) ;;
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
    spellDictionaries = pkgs.runCommand "geo-hunspell" {} ''
      mkdir $out
      ln -s ${pkgs.hunspellDicts.en_US}/share/hunspell/en_US.{aff,dic} $out/
      printf 'SET UTF-8\nWORDCHARS \x27\n\nSFX M Y 1\nSFX M 0 \x27s .\n' > $out/geo.aff
      { wc -l < ${./words.txt}; sed 's|$|/M|' ${./words.txt}; } > $out/geo.dic
    '';
    # Precompile Nix package autoloads once at build time so startup skips
    # scanning ELPA directories (`package-activate-all`, ~248ms -> <5ms).
    # Rewrite typst-ts-mode's unexpanded `(define-compilation-mode ...)` autoload
    # into a plain `autoload` so startup doesn't fail or eagerly load `compile`.
    packageQuickstart = pkgs.runCommand "geo-package-quickstart" {} ''
      mkdir -p $out
      HOME="$TMPDIR" ${emacs}/bin/emacs -Q --batch --eval '
        (let ((qs "'"$out"'/package-quickstart.el"))
          (require (quote package))
          (setq package-quickstart t
                package-quickstart-file qs
                package-archives nil)
          (package-quickstart-refresh)
          (with-temp-buffer
            (insert-file-contents qs)
            (goto-char (point-min))
            (while (re-search-forward "^(define-compilation-mode typst-ts-compilation-mode\\b" nil t)
              (let ((beg (match-beginning 0)))
                (goto-char beg)
                (forward-sexp 1)
                (delete-region beg (point))
                (insert "(autoload \x27typst-ts-compilation-mode \"typst-ts-compile\" \"Customized major mode for typst watch compilation.\" t)")))
            (write-region (point-min) (point-max) qs))
          (byte-compile-file qs))'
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
        primaryColor = "#171a2b";
        primaryTextColor = "#e8ecff";
        primaryBorderColor = "#4a4f69";
        secondaryColor = "#1d2235";
        secondaryTextColor = "#e8ecff";
        secondaryBorderColor = "#79a8ff";
        tertiaryColor = "#141726";
        tertiaryTextColor = "#c6daff";
        tertiaryBorderColor = "#4a4f69";
        lineColor = "#79a8ff";
        textColor = "#e8ecff";
        mainBkg = "#171a2b";
        nodeBorder = "#4a4f69";
        clusterBkg = "#111322";
        clusterBorder = "#383b4f";
        edgeLabelBackground = "#0d0e1c";
        actorBkg = "#171a2b";
        actorBorder = "#4a4f69";
        actorTextColor = "#e8ecff";
        signalColor = "#79a8ff";
        signalTextColor = "#e8ecff";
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
          dockerfile-mode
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
          svg-lib
          svg-tag-mode
          hl-todo
          rainbow-delimiters
          pulsar
          indent-bars
          spacious-padding
          tabspaces
          ligature
          logos
          typo
          focus
          olivetti
          binder
          mixed-pitch
          synosaurus
          wordnut
          org-remark
          palimpsest
          org-wc
          ox-pandoc
          ox-epub
          ox-gfm
          ox-typst
          typst-ts-mode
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
          valign
          org-fragtog
          org-super-agenda
          org-transclusion
          org-cliplink
          auctex
          cdlatex
          org-tidy
          org-roam
          consult-org-roam
          org-roam-ui
          citar
          citar-org-roam
          citar-embark
          citeproc
          biblio
          org-noter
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
          robe
          rspec-mode
          minitest
          rake
          projectile-rails
          web-mode
          jtsx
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
              tree-sitter-typst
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
      "harper-ls/dictionary.txt".source = ./words.txt;
      "emacs/init.el" = {
        source = ./init.el;
        force = true;
      };
      "emacs/early-init.el" = {
        source = ./early-init.el;
        force = true;
      };
      "emacs/lisp" = {
        source = ./lisp;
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
        (defvar geo-writing-directory (expand-file-name "~/writing/"))
        (defvar geo-ghostel-module-directory "${ghostelDir}/")
        (defvar geo-font "${style.font}")
        (defvar geo-font-size ${toString style.fontSize})
        (defvar geo-sans-font "${style.sansFont}")
        (defvar geo-serif-font "${style.serifFont}")
        (defvar geo-condensed-font "${style.condensedFont}")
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
      papersDir=${lib.escapeShellArg "${config.home.homeDirectory}/library/papers"}
      if [ -z "''${DRY_RUN_CMD:-}" ]; then
        mkdir -p "$orgDir/roam" "$orgDir/roam/daily" "$orgDir/files" "$papersDir" "$HOME/writing"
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
        if [ ! -e "$orgDir/references.bib" ]; then
          printf '%s\n' '% GeoMacs BibTeX Library — managed with citar & biblio' > "$orgDir/references.bib"
        fi
        if [ ! -e "$orgDir/elfeed.org" ]; then
          install -m 644 ${./org/elfeed.org} "$orgDir/elfeed.org"
        fi
      fi
    '';
  };
}
