{config, ...}: let
  flakeConfig = config;
in {
  modules.nixos.fish = {
    config,
    lib,
    pkgs,
    ...
  }: {
    home-manager.sharedModules = [flakeConfig.modules.homeManager.fish];
    programs.fish.enable = true;
    # NixOS's default l/ll/ls aliases hide the real command in history; fish's
    # own ls and ll functions stand in for them.
    environment.shellAliases = lib.mkForce {};
    users.users.${config.workstation.username}.shell = pkgs.fish;
  };
  modules.homeManager."fish" = {
    config,
    lib,
    pkgs,
    ...
  }: let
    m = import ../../appearance/_modus.nix;

    fishColours = lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: "set -g fish_${name} ${value}") {
      color_normal = m.bare m.fg-main;
      color_command = m.bare m.accent;
      color_keyword = m.bare m.magenta-cooler;
      color_param = m.bare m.fg-main;
      color_option = m.bare m.fg-main;
      color_quote = m.bare m.blue-warmer;
      color_redirection = m.bare m.magenta-warmer;
      color_end = m.bare m.magenta-warmer;
      color_operator = m.bare m.magenta-warmer;
      color_escape = m.bare m.magenta-warmer;
      color_comment = m.bare m.fg-dim;
      color_autosuggestion = m.bare m.fg-dim;
      color_error = m.bare m.red;
      color_valid_path = "--underline";
      color_cancel = "-r";
      color_search_match = "--background=${m.bare m.bg-active}";
      color_selection = "--background=${m.bare m.bg-region}";
      color_history_current = "--bold";
      color_cwd = m.bare m.accent;
      color_cwd_root = m.bare m.red;
      color_user = m.bare m.fg-main;
      color_host = m.bare m.fg-main;
      color_host_remote = m.bare m.yellow-warmer;
      color_status = m.bare m.red;
      pager_color_prefix = "${m.bare m.accent} --bold";
      pager_color_completion = m.bare m.fg-main;
      pager_color_description = "${m.bare m.fg-dim} --italics";
      pager_color_progress = "${m.bare m.fg-main} --background=${m.bare m.bg-active}";
      pager_color_selected_background = "--background=${m.bare m.selected}";
      pager_color_selected_completion = m.bare m.on-selected;
      pager_color_selected_description = m.bare m.on-selected;
      pager_color_selected_prefix = "${m.bare m.accent} --bold";
    });

    # Pre-generate one unified static Fish init script at build time instead of
    # running each tool's init/hook subprocess on every interactive shell start.
    fishInit = pkgs.runCommand "fish-init.fish" {} (
      ''
        : > $out
      ''
      + lib.optionalString config.programs.starship.enable ''
        {
          echo 'if test "$TERM" != dumb -a "$TERM" != linux'
          ${pkgs.starship}/bin/starship init fish --print-full-init
          echo 'enable_transience'
          echo 'end'
        } >> $out
      ''
      + lib.optionalString config.programs.zoxide.enable ''
        ${pkgs.zoxide}/bin/zoxide init fish >> $out
      ''
      + lib.optionalString config.programs.atuin.enable ''
        HOME="$TMPDIR" ${pkgs.atuin}/bin/atuin init fish >> $out
      ''
      + lib.optionalString config.programs.direnv.enable ''
        {
          echo 'if not functions -q __direnv_export_eval'
          ${pkgs.direnv}/bin/direnv hook fish
          echo 'end'
        } >> $out
      ''
      + lib.optionalString config.programs.carapace.enable ''
        # Pass the real config dir so carapace does not hardcode $TMPDIR in fish_add_path.
        XDG_CONFIG_HOME="${config.xdg.configHome}" HOME="$TMPDIR" ${pkgs.carapace}/bin/carapace _carapace fish >> $out
      ''
    );
  in {
    programs.man.generateCaches = false;

    programs.fish = {
      enable = true;
      generateCompletions = false;
      # A function, so `cl` stays `cl` on the command line (no expansion).
      shellAliases.cl = "claude";
      interactiveShellInit =
        (builtins.readFile ./data/config.fish)
        + ''

          # Command-line highlighting in Modus's code colours, as in Emacs:
          # commands violet, arguments white, strings blue, comments grey.
          ${fishColours}

          source ${fishInit}
        '';
      functions.fish_user_key_bindings.body = builtins.readFile ./data/fish_user_key_bindings.fish;
    };

    # Starship's Jetpack preset from nixpkgs: plain coloured text, no segment
    # backgrounds, so it reads the same in foot and Emacs terminals.
    programs.starship = {
      enable = true;
      enableFishIntegration = false;
      enableTransience = true;
      settings = builtins.fromTOML (builtins.readFile "${pkgs.starship}/share/starship/presets/jetpack.toml");
    };
  };
}
