{
  flake.modules.homeManager.development = {
    config,
    lib,
    pkgs,
    ...
  }: let
    generalSkills = [
      "debug-coach"
      "explain-code"
      "guideme"
      "pair-split"
      "quiz"
      "review-fix"
      "socratic-tutor"
      "teach-review"
    ];
    claudeOnlySkills = [
      "improve-system"
    ];
    mkSkillFiles = prefix: names:
      lib.listToAttrs (map (name:
        lib.nameValuePair "${prefix}/${name}" {
          source = ./skills + "/${name}";
          recursive = true;
          force = true;
        })
      names);

    claudeSettings = pkgs.writeText "claude-settings.json" (builtins.toJSON {
      model = "opus";
      statusLine = {
        type = "command";
        command = "input=$(cat); cwd=$(echo \"$input\" | jq -r '.workspace.current_dir'); model=$(echo \"$input\" | jq -r '.model.display_name'); dir=$(echo \"$cwd\" | sed \"s|^$HOME|~|\"); branch=$(git -C \"$cwd\" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null); printf '\\033[97m\\357\\214\\223 \\033[36m%s\\033[0m' \"$dir\"; [ -n \"$branch\" ] && printf ' \\033[92m\\357\\207\\223 %s\\033[0m' \"$branch\"; printf ' \\033[90m%s\\033[0m' \"$model\"";
      };
      enabledPlugins = {
        "clangd-lsp@claude-plugins-official" = true;
        "gopls-lsp@claude-plugins-official" = true;
      };
      modelSettings = {
        "claude-opus-5-5" = {
          effortLevel = "medium";
          autoCompactWindow = 200000;
        };
        "claude-fable-5-2" = {
          effortLevel = "high";
        };
      };
      theme = "dark-daltonized";
      autoMode.allow = [
        "$defaults"
        "Bash(cmake:*)"
        "Bash(ctest:*)"
        "Bash(clang-format:*)"
        "Bash(nix flake check:*)"
        "Bash(nr:*)"
      ];
    });
    settingsPath = "${config.home.homeDirectory}/.claude/settings.json";
  in {
    home.file =
      {
        ".claude/CLAUDE.md" = {
          source = ./rules.md;
          force = true;
        };
        ".gemini/config/GEMINI.md" = {
          source = ./rules.md;
          force = true;
        };
      }
      // mkSkillFiles ".claude/skills" (generalSkills ++ claudeOnlySkills)
      // mkSkillFiles ".gemini/config/skills" generalSkills;

    # Merge only portable keys into ~/.claude/settings.json so Claude Code can
    # keep writing runtime state and local project/machine notes stay out of git.
    home.activation.claudeSettings = lib.hm.dag.entryAfter ["writeBoundary"] ''
      settings=${lib.escapeShellArg settingsPath}
      settingsDir="$(${pkgs.coreutils}/bin/dirname "$settings")"

      if [ -n "''${DRY_RUN_CMD:-}" ]; then
        echo "Would converge portable Claude settings in $settings"
      else
        ${pkgs.coreutils}/bin/mkdir -p "$settingsDir"
        temporary="$(${pkgs.coreutils}/bin/mktemp "$settingsDir/.settings.json.XXXXXX")"
        trap '${pkgs.coreutils}/bin/rm -f "$temporary"' EXIT

        if [ -f "$settings" ] && ${pkgs.jq}/bin/jq -e . "$settings" >/dev/null 2>&1; then
          ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$settings" ${claudeSettings} > "$temporary"
          ${pkgs.coreutils}/bin/chmod --reference="$settings" "$temporary"
        else
          ${pkgs.jq}/bin/jq . ${claudeSettings} > "$temporary"
          ${pkgs.coreutils}/bin/chmod 600 "$temporary"
        fi

        if [ -f "$settings" ] && ${pkgs.diffutils}/bin/cmp -s "$settings" "$temporary"; then
          ${pkgs.coreutils}/bin/rm -f "$temporary"
        else
          ${pkgs.coreutils}/bin/mv "$temporary" "$settings"
        fi
        trap - EXIT
      fi
    '';
  };
}
