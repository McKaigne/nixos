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
      nnn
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
        themes.modus-vivendi-tinted.src = pkgs.writeText "modus-vivendi-tinted.tmTheme" batTheme;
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
