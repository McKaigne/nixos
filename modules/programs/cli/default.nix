{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.nixos.cli = {pkgs, ...}: {
    home-manager.sharedModules = [flakeConfig.flake.modules.homeManager.cli];
    environment.systemPackages = with pkgs; [
      psmisc
      tree
      eza
      dysk
      silicon
      tealdeer
      dust
      procs
      ripgrep
      fd
      jq
      jnv
      sd
      xh
      vivid
      repomix
      aria2
      p7zip
      unrar
      unzip
      wget
    ];
  };

  flake.modules.homeManager.cli = {
    lib,
    pkgs,
    ...
  }: let
    m = import ../../appearance/_modus.nix;
    # A TextMate theme for bat with modus-vivendi-tinted's code colors.
    scope = name: scope: settings: {inherit name scope settings;};
    batTheme = lib.generators.toPlist {escape = true;} {
      name = "Modus Vivendi Tinted";
      settings = [
        {
          settings = {
            background = m.bg-main;
            foreground = m.fg-main;
            caret = m.fg-main;
            selection = m.bg-region;
            lineHighlight = m.bg-dim;
            gutter = m.bg-main;
            gutterForeground = m.fg-dim;
          };
        }
        (scope "Comment" "comment" {foreground = m.syntax.comment;})
        (scope "Docstring" "comment.block.documentation, string.quoted.docstring" {foreground = m.syntax.docstring;})
        (scope "String" "string" {foreground = m.syntax.string;})
        (scope "Regexp" "string.regexp" {foreground = m.syntax.regexp;})
        (scope "Keyword" "keyword, storage, keyword.operator.word" {foreground = m.syntax.keyword;})
        (scope "Operator" "keyword.operator" {foreground = m.fg-main;})
        (scope "Constant" "constant, constant.numeric, constant.language" {foreground = m.syntax.constant;})
        (scope "Escape" "constant.character.escape" {foreground = m.syntax.regexp;})
        (scope "Function" "entity.name.function, support.function, meta.function-call" {foreground = m.syntax.fnname;})
        (scope "Type" "entity.name.type, entity.name.class, support.type, support.class, storage.type" {foreground = m.syntax.type;})
        (scope "Variable" "variable, variable.parameter" {foreground = m.syntax.variable;})
        (scope "Plain variable" "variable.other.readwrite" {foreground = m.fg-main;})
        (scope "Builtin" "support.function.builtin, variable.language" {foreground = m.syntax.builtin;})
        (scope "Preprocessor" "meta.preprocessor, keyword.control.import, keyword.control.directive" {foreground = m.syntax.preprocessor;})
        (scope "Property" "variable.other.property, support.type.property-name, entity.other.attribute-name" {foreground = m.syntax.property;})
        (scope "Tag" "entity.name.tag" {foreground = m.syntax.keyword;})
        (scope "Heading" "markup.heading, entity.name.section" {foreground = m.fg-main; fontStyle = "bold";})
        (scope "Bold" "markup.bold" {fontStyle = "bold";})
        (scope "Italic" "markup.italic" {fontStyle = "italic";})
        (scope "Link" "markup.underline.link" {foreground = m.accent;})
        (scope "Inserted" "markup.inserted" {foreground = m.fg-added; background = m.bg-added;})
        (scope "Deleted" "markup.deleted" {foreground = m.fg-removed; background = m.bg-removed;})
        (scope "Changed" "markup.changed" {foreground = m.fg-changed; background = m.bg-changed;})
        (scope "Invalid" "invalid" {foreground = m.red;})
      ];
    };
    batThemeFile = pkgs.writeText "modus-vivendi-tinted.tmTheme" batTheme;
  in {
    # Noctalia's old bat template left its own config here.
    xdg.configFile."bat/config".force = true;

    programs = {
      zoxide = {
        enable = true;
        enableBashIntegration = true;
        enableFishIntegration = true;
      };

      fzf = {
        enable = true;
        enableBashIntegration = true;
        enableFishIntegration = true;
        defaultCommand = "${pkgs.fd}/bin/fd --type f --strip-cwd-prefix --hidden --follow --exclude .git";
        fileWidget = {
          command = "${pkgs.fd}/bin/fd --type f --strip-cwd-prefix --hidden --follow --exclude .git";
          options = ["--preview '${pkgs.bat}/bin/bat -n --color=always --line-range :500 {}'" "--preview-window=right:60%:wrap"];
        };
        changeDirWidget = {
          command = "${pkgs.fd}/bin/fd --type d --strip-cwd-prefix --hidden --follow --exclude .git";
          options = ["--preview '${pkgs.eza}/bin/eza --tree --level=2 --color=always {} | head -200'" "--preview-window=right:60%:wrap"];
        };
        historyWidget.command = "";
        defaultOptions = [
          "--height=50%"
          "--layout=reverse"
          "--border=none"
          "--info=inline"
          "--prompt='➜ '"
          "--pointer='▶'"
          "--marker='✓'"
        ];
        # Modus Vivendi over the terminal's own (glass) background.
        colors = {
          fg = m.fg-main;
          bg = "-1";
          preview-bg = "-1";
          "fg+" = m.on-selected;
          "bg+" = m.selected;
          hl = m.accent;
          "hl+" = m.accent;
          info = m.fg-dim;
          header = m.accent3;
          prompt = m.accent;
          pointer = m.accent;
          marker = m.accent2;
          spinner = m.accent2;
          border = m.bg-inactive;
          label = m.fg-main;
          selected-bg = m.bg-dim;
          query = m.fg-main;
          gutter = "-1";
        };
      };

      carapace = {
        enable = true;
        enableBashIntegration = true;
        enableFishIntegration = true;
      };

      atuin = {
        enable = true;
        enableBashIntegration = true;
        enableFishIntegration = true;
        settings = {
          style = "compact";
          inline_height = 20;
          show_preview = true;
          update_check = false;
          theme.name = "modus-vivendi-tinted";
        };
        themes."modus-vivendi-tinted" = {
          theme.name = "modus-vivendi-tinted";
          colors = {
            AlertInfo = m.green;
            AlertWarn = m.yellow;
            AlertError = m.red;
            Annotation = m.fg-dim;
            Base = m.fg-main;
            Guidance = m.fg-alt;
            Important = m.accent;
            Title = m.accent3;
            Muted = m.fg-dim;
            SyntaxCommand = m.syntax.fnname;
            SyntaxFlag = m.syntax.keyword;
            SyntaxString = m.syntax.string;
            SyntaxVariable = m.syntax.variable;
            SyntaxOperator = m.fg-main;
            SyntaxComment = m.syntax.comment;
          };
        };
      };

      bat = {
        enable = true;
        config.theme = "modus-vivendi-tinted";
        themes.modus-vivendi-tinted.src = batThemeFile;
      };

      yazi = {
        enable = true;
        enableBashIntegration = true;
        enableFishIntegration = true;
        shellWrapperName = "y";
        settings = {
          mgr = {
            show_hidden = true;
            sort_by = "natural";
            sort_dir_first = true;
            linemode = "size";
          };
        };
        # Modus Vivendi Tinted over Foot's frosted glass background.
        theme = {
          app = {
            overall = {};
          };
          mgr = {
            cwd = {fg = m.accent2;};
            find_keyword = {
              fg = m.yellow-warmer;
              bold = true;
              italic = true;
              underline = true;
            };
            find_position = {
              fg = m.accent3;
              bold = true;
            };
            symlink_target = {italic = true;};
            marker_copied = {
              fg = m.green;
              bg = m.green;
            };
            marker_cut = {
              fg = m.red;
              bg = m.red;
            };
            marker_marked = {
              fg = m.accent2;
              bg = m.accent2;
            };
            marker_selected = {
              fg = m.accent;
              bg = m.accent;
            };
            marker_symbol = "│";
            count_copied = {
              fg = m.bg-main;
              bg = m.green;
            };
            count_cut = {
              fg = m.bg-main;
              bg = m.red;
            };
            count_selected = {
              fg = m.bg-main;
              bg = m.accent;
            };
            border_symbol = "│";
            border_style = {fg = m.bg-active;};
            syntect_theme = "${batThemeFile}";
          };
          tabs = {
            active = {
              fg = m.on-selected;
              bg = m.selected;
              bold = true;
            };
            inactive = {
              fg = m.fg-dim;
              bg = m.bg-dim;
            };
            sep_inner = {
              open = "";
              close = "";
            };
            sep_outer = {
              open = "";
              close = "";
            };
          };
          mode = {
            normal_main = {
              fg = m.on-selected;
              bg = m.selected;
              bold = true;
            };
            normal_alt = {
              fg = m.fg-alt;
              bg = m.bg-dim;
            };
            select_main = {
              fg = m.bg-main;
              bg = m.accent;
              bold = true;
            };
            select_alt = {
              fg = m.accent;
              bg = m.bg-dim;
            };
            unset_main = {
              fg = m.bg-main;
              bg = m.red;
              bold = true;
            };
            unset_alt = {
              fg = m.red;
              bg = m.bg-dim;
            };
          };
          indicator = {
            parent = {
              bg = m.bg-inactive;
              fg = m.fg-main;
            };
            current = {
              bg = m.selected;
              fg = m.on-selected;
              bold = true;
            };
            preview = {
              bg = m.bg-dim;
              fg = m.fg-main;
            };
            padding = {
              open = " ";
              close = " ";
            };
          };
          status = {
            overall = {};
            sep_left = {
              open = "";
              close = "";
            };
            sep_right = {
              open = "";
              close = "";
            };
            perm_sep = {fg = m.fg-dim;};
            perm_type = {fg = m.green-cooler;};
            perm_read = {fg = m.yellow-warmer;};
            perm_write = {fg = m.red-cooler;};
            perm_exec = {fg = m.cyan;};
            progress_label = {
              fg = m.fg-main;
              bold = true;
            };
            progress_normal = {
              fg = m.accent;
              bg = m.bg-inactive;
            };
            progress_error = {
              fg = m.fg-main;
              bg = m.bg-red-intense;
            };
          };
          which = {
            border = {fg = m.border;};
            border_set = {as = "rounded";};
            cols = 3;
            mask = {};
            cand = {fg = m.accent2;};
            rest = {fg = m.fg-dim;};
            desc = {fg = m.accent3;};
            separator = "  ";
            separator_style = {fg = m.fg-dim;};
          };
          confirm = {
            border = {fg = m.border;};
            border_set = {as = "rounded";};
            title = {
              fg = m.accent;
              bold = true;
            };
            body = {fg = m.fg-main;};
            list = {fg = m.fg-alt;};
            btn_yes = {
              fg = m.on-selected;
              bg = m.selected;
              bold = true;
            };
            btn_no = {fg = m.fg-dim;};
            btn_labels = ["  [Y]es  " "  (N)o  "];
          };
          spot = {
            border = {fg = m.border;};
            border_set = {as = "rounded";};
            title = {
              fg = m.accent;
              bold = true;
            };
            tbl_col = {fg = m.blue-warmer;};
            tbl_cell = {
              fg = m.yellow-warmer;
              bg = m.bg-inactive;
            };
          };
          notify = {
            border_set = {as = "rounded";};
            title_info = {fg = m.green;};
            title_warn = {fg = m.yellow-warmer;};
            title_error = {fg = m.red;};
          };
          pick = {
            border = {fg = m.border;};
            border_set = {as = "rounded";};
            active = {
              fg = m.on-selected;
              bg = m.selected;
              bold = true;
            };
            inactive = {fg = m.fg-main;};
          };
          input = {
            border = {fg = m.accent;};
            border_set = {as = "rounded";};
            title = {fg = m.accent;};
            value = {fg = m.fg-main;};
            hint = {
              fg = m.fg-dim;
              italic = true;
            };
            selected = {
              fg = m.fg-main;
              bg = m.bg-region;
            };
          };
          cmp = {
            border = {fg = m.border;};
            border_set = {as = "rounded";};
            active = {
              fg = m.on-selected;
              bg = m.selected;
            };
            inactive = {fg = m.fg-main;};
          };
          tasks = {
            border = {fg = m.border;};
            border_set = {as = "rounded";};
            title = {fg = m.accent;};
            hovered = {
              fg = m.on-selected;
              bg = m.selected;
              bold = true;
            };
          };
          help = {
            border = {fg = m.border;};
            border_set = {as = "rounded";};
            chord = {fg = m.accent2;};
            action = {fg = m.fg-main;};
            hovered = {
              fg = m.on-selected;
              bg = m.selected;
              bold = true;
            };
          };
          filetype = {
            rules = [
              {
                mime = "**/image/*";
                fg = m.yellow-warmer;
              }
              {
                mime = "**/{audio,video}/*";
                fg = m.accent3;
              }
              {
                mime = "**/application/{zip,rar,7z*,tar,gzip,xz,zstd,bzip*,lzma,compress,archive,cpio,arj,xar,ms-cab*}";
                fg = m.red-cooler;
              }
              {
                mime = "**/application/{pdf,doc,rtf}";
                fg = m.cyan;
              }
              {
                mime = "vfs/{absent,stale}";
                fg = m.fg-dim;
              }
              {
                url = "*";
                is = "orphan";
                bg = m.bg-red-intense;
                fg = m.fg-main;
              }
              {
                url = "*";
                is = "exec";
                fg = m.green;
              }
              {
                url = "*";
                is = "dummy";
                bg = m.bg-red-intense;
                fg = m.fg-main;
              }
              {
                url = "*/";
                is = "dummy";
                bg = m.bg-red-intense;
                fg = m.fg-main;
              }
              {
                url = "*/";
                fg = m.blue-warmer;
                bold = true;
              }
            ];
          };
        };
      };
    };

    xdg.configFile."repomix/repomix.config.json" = {
      text = builtins.toJSON {
        output = {
          # Relative to CWD so output never lands in world-writable /tmp.
          filePath = "repomix-output.xml";
          style = "xml";
          copyToClipboard = true;
          showLineNumbers = false;
          topFilesLength = 5;
        };
        ignore = {
          useGitignore = true;
          useDefaultPatterns = true;
          customPatterns = [
            "**/flake.lock"
            "**/result"
            "**/node_modules/**"
            "**/target/**"
            "**/*cache*"
            "**/*Cache*"
            "**/*.log"
            "**/*.sqlite*"
            "**/*.db*"
            "**/*.bin"
            "**/*.dat"
            "**/*asar*"
            "**/BraveSoftware/**"
            "**/brave/**"
            "**/chromium/**"
            "**/floorp/**"
            "**/librewolf/**"
            "**/mozilla/**"
            "**/google-chrome/**"
            "**/net.imput.helium/**"
            "**/Bitwarden/**"
            "**/obsidian/**"
            "**/Ferdium/**"
            "**/obs-studio/**"
            "**/*credential*"
            "**/*token*"
            "**/*secret*"
            "**/*.key"
            "**/gh/hosts.yml"
            "**/*.jpg"
            "**/*.png"
            "**/*.webp"
            "**/*.wasm"
          ];
        };
        security.enableSecurityCheck = true;
      };
      force = true;
    };
  };
}
