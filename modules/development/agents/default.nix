{
  modules.homeManager.development = {
    config,
    lib,
    pkgs,
    ...
  }: let
    generalSkills = [
      "bug-to-property"
      "debug-coach"
      "explain-code"
      "guideme"
      "handoff"
      "pair-split"
      "ponytail"
      "quiz"
      "review-fix"
      "socratic-tutor"
      "superpowers"
      "systematic-debugging"
      "teach-review"
      "token-hygiene"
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

    converge = import ../../lib/_converge.nix {inherit pkgs lib;};
    portableClaudeSettings = {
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
        "Bash(ctest:*)"
        "Bash(clang-format:*)"
      ];
    };
    settingsPath = "${config.home.homeDirectory}/.claude/settings.json";
  in {
    home.file =
      {
        ".claude/CLAUDE.md" = {
          source = ./rules.md;
          force = true;
        };
        ".codex/AGENTS.md" = {
          source = ./rules.md;
          force = true;
        };
        ".gemini/config/GEMINI.md" = {
          source = ./rules.md;
          force = true;
        };
      }
      // mkSkillFiles ".claude/skills" (generalSkills ++ claudeOnlySkills)
      // mkSkillFiles ".codex/skills" generalSkills
      // mkSkillFiles ".gemini/config/skills" generalSkills;

    # Merge only portable keys into ~/.claude/settings.json so Claude Code can
    # keep writing runtime state and local project/machine notes stay out of git.
    home.activation.claudeSettings = lib.hm.dag.entryAfter ["writeBoundary"] (converge.json {
      path = settingsPath;
      jqFilter = ". * ${builtins.toJSON portableClaudeSettings}";
      mode = "600";
      label = "portable Claude settings in ${settingsPath}";
    });
  };
}
