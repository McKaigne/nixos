{config, ...}: let
  flakeConfig = config;
in {
  # Per-host opt-in gaming suite: Steam + declarative Proton/dwproton runners,
  # Gamescope, GameMode, scx_lavd scheduler, ntsync, LACT, non-Steam/gacha
  # launchers, controller drivers, and Modus Vivendi Tinted MangoHud.
  flake.modules.nixos.gaming = {
    config,
    pkgs,
    ...
  }: let
    user = config.workstation.username;
  in {
    home-manager.sharedModules = [flakeConfig.flake.modules.homeManager.gaming];

    programs.steam = {
      enable = true;
      extest.enable = true; # Steam Input translation on Wayland
      protontricks.enable = true;
      # Avoid opening Steam LAN game-transfer ports on untrusted local networks.
      localNetworkGameTransfers.openFirewall = false;
      # Declaratively managed Proton runners: `nix flake update` updates them
      # and weekly `nh clean --keep-since 14d` prunes old versions automatically.
      extraCompatPackages = with pkgs; [
        proton-ge-bin
        dwproton-bin
        proton-cachyos-bin
      ];
    };

    programs.gamescope = {
      enable = true;
      capSysNice = true;
      enableWsi = true;
    };

    programs.gamemode = {
      enable = true;
      enableRenice = true;
      settings = {
        general = {
          renice = 10;
          ioprio = 0;
          softrealtime = "auto";
          inhibit_screensaver = 1;
        };
        cpu = {
          park_cores = "no";
          pin_cores = "yes";
        };
      };
    };

    users.users.${user}.extraGroups = ["gamemode"];

    # Kernel 6.18 builds ntsync & tcp_bbr as loadable modules.
    boot.kernelModules = [
      "ntsync"
      "tcp_bbr"
    ];

    # Allow active-seat users (via uaccess ACL) to open /dev/ntsync without world-writable 0666.
    services.udev.extraRules = ''
      KERNEL=="ntsync", MODE="0660", TAG+="uaccess"
    '';

    # sched_ext user-space scheduler (`services.scx` was removed in this nixpkgs).
    # scx_lavd Auto mode prioritizes latency-critical gaming & audio tasks.
    services.scx-loader = {
      enable = true;
      config = {
        default_sched = "scx_lavd";
        default_mode = "Auto";
      };
    };

    boot.kernel.sysctl = {
      # Skip periodic NMI watchdog interrupts across Zen 3 cores.
      "kernel.nmi_watchdog" = 0;
      # Reduce online/gacha game ping jitter under background traffic.
      "net.core.default_qdisc" = "cake";
      "net.ipv4.tcp_congestion_control" = "bbr";
    };

    # Higher open-file descriptor cap for DXVK/esync/shader-heavy prefixes.
    security.pam.loginLimits = [
      {
        domain = "@users";
        type = "soft";
        item = "nofile";
        value = "524288";
      }
      {
        domain = "@users";
        type = "hard";
        item = "nofile";
        value = "524288";
      }
    ];

    # RX 7600 GPU tuning daemon & GUI (`settings` left unset so GUI edits save).
    services.lact.enable = true;

    # Controller udev rules and Bluetooth Xbox driver.
    hardware.steam-hardware.enable = true;
    hardware.xpadneo.enable = true;

    environment.sessionVariables = {
      # Expand Mesa RADV shader cache from 1G default to 12G to avoid eviction stutter.
      MESA_SHADER_CACHE_MAX_SIZE = "12G";
      PROTON_USE_NTSYNC = "1";
    };

    environment.systemPackages = with pkgs; [
      protonplus
      vulkan-tools
      umu-launcher
      heroic
      prismlauncher
    ];
  };

  flake.modules.homeManager.gaming = {
    config,
    lib,
    pkgs,
    ...
  }: let
    m = import ../../appearance/_modus.nix;
    style = import ../../appearance/_style.nix;
    heroicDir = "${config.xdg.configHome}/heroic";
    heroicThemesDir = "${heroicDir}/themes";
    heroicConfig = "${heroicDir}/config.json";
    heroicStoreDir = "${heroicDir}/store";
    heroicStoreConfig = "${heroicStoreDir}/config.json";
    prismCfg = "${config.xdg.dataHome}/PrismLauncher/prismlauncher.cfg";
  in {
    programs.mangohud = {
      enable = true;
      # Keep MangoHud scoped per game so desktop Wayland apps never load it.
      enableSessionWide = false;
      settings = {
        # Modus Vivendi Tinted palette (6-char hex without #).
        background_color = m.bare m.bg-main;
        background_alpha = 0.72;
        round_corners = 8;
        text_color = m.bare m.fg-main;
        text_outline = true;
        text_outline_color = m.bare m.bg-main;
        text_outline_thickness = 1.5;
        gpu_color = m.bare m.accent;
        cpu_color = m.bare m.blue-warmer;
        vram_color = m.bare m.cyan-cooler;
        ram_color = m.bare m.magenta;
        engine_color = m.bare m.fg-dim;
        frametime_color = m.bare m.cyan;
        fps_color_change = true;
        fps_value = "60,144";
        fps_color = "${m.bare m.red},${m.bare m.yellow-warmer},${m.bare m.green}";

        font_file = "${pkgs.lilex}/share/fonts/truetype/Lilex-Regular.ttf";
        font_size = 18;
        position = "top-left";
        offset_x = 12;
        offset_y = 12;
        table_columns = 3;

        fps = true;
        fps_metrics = "avg,0.01";
        frametime = true;
        frame_timing = true;
        gpu_stats = true;
        gpu_temp = true;
        gpu_power = true;
        vram = true;
        cpu_stats = true;
        cpu_temp = true;
        ram = true;
        gamemode = true;
        winesync = true;

        # F-keyless toggle bindings suited for 60%/65% keyboards.
        toggle_hud = "Shift_R+BackSpace";
        toggle_hud_position = "Shift_R+Home";
      };
    };

    # Stable runner paths for Heroic/umu synced with flake updates.
    xdg.dataFile = {
      "proton-runners/dwproton".source = pkgs.dwproton-bin.steamcompattool;
      "proton-runners/proton-ge".source = pkgs.proton-ge-bin.steamcompattool;
      "proton-runners/proton-cachyos".source = pkgs.proton-cachyos-bin.steamcompattool;

      # Expose Nix-managed Proton runners where Heroic scans Steam compat tools.
      "Steam/compatibilitytools.d/dwproton".source = pkgs.dwproton-bin.steamcompattool;
      "Steam/compatibilitytools.d/proton-ge".source = pkgs.proton-ge-bin.steamcompattool;
      "Steam/compatibilitytools.d/proton-cachyos".source = pkgs.proton-cachyos-bin.steamcompattool;
    };

    # Heroic 2.22.4 custom theme (injected as `<style class="customTheme">` with
    # `document.body.className = "modus-vivendi-tinted"` via `getThemeCSS`).
    # Flat `#0d0e1c` surfaces match Umbriel's `crisp-glass` pedestal 1:1.
    xdg.configFile."heroic/themes/modus-vivendi-tinted.css" = {
      force = true;
      text = ''
        :root,
        body.modus-vivendi-tinted {
          --default-primary-font-family: "${style.sansFont}", sans-serif;
          --default-secondary-font-family: "${style.sansFont}", sans-serif;
          --primary-font-family: "${style.sansFont}", sans-serif;
          --secondary-font-family: "${style.sansFont}", sans-serif;
          --actions-font-family: "${style.sansFont}", sans-serif;
          --content-font-family: "${style.sansFont}", sans-serif;
        }

        body.modus-vivendi-tinted {
          --background: ${m.bg-main};
          --body-background: ${m.bg-main};
          --background-darker: ${m.bg-main};
          --background-darker-80: ${m.rgba m.bg-main 0.85};
          --current-background: ${m.bg-main};
          --navbar-background: ${m.bg-main};
          --sidebar-background: ${m.bg-main};
          --gradient-body-background: ${m.bg-main};
          --background-gradient: ${m.bg-main};

          --navbar-active-background: ${m.bg-dim};
          --input-background: ${m.bg-dim};
          --modal-background: ${m.bg-dim};
          --modal-border: ${m.bg-inactive};
          --modal-backdrop: ${m.rgba m.bg-main 0.8};
          --icons-background: ${m.bg-dim};
          --search-bar-background: ${m.bg-dim};
          --search-bar-border: ${m.bg-inactive};
          --background-secondary: ${m.bg-dim};
          --tour-popup-background: ${m.bg-dim};

          --background-hover: ${m.bg-inactive};
          --background-light: ${m.bg-inactive};
          --background-lighter: ${m.bg-inactive};
          --divider: ${m.bg-inactive};
          --sidebar-divider-color: ${m.bg-inactive};
          --sidebar-active-item-background: ${m.selected};

          --osk-background: ${m.bg-main};
          --osk-button-background: ${m.bg-dim};
          --osk-button-border: ${m.bg-inactive};
          --controller-hints-background: transparent;

          --neutral-01: ${m.bg-main};
          --neutral-02: ${m.bg-dim};
          --neutral-03: ${m.bg-inactive};
          --neutral-04: ${m.bg-active};
          --neutral-05: ${m.fg-dim};
          --neutral-06: ${m.fg-alt};
          --neutral-07: ${m.fg-main};
          --neutral-08: ${m.fg-main};

          --text-default: ${m.fg-main};
          --text-title: ${m.fg-main};
          --text-primary: ${m.fg-main};
          --text-secondary: ${m.fg-dim};
          --text-muted: ${m.fg-dim};
          --text-tertiary: ${m.bg-main};
          --text-quartenary: ${m.bg-active};
          --text-hover: ${m.accent};

          --navbar-accent: ${m.fg-main};
          --navbar-active: ${m.on-selected};
          --navbar-inactive: ${m.fg-dim};
          --action-icon: ${m.fg-dim};
          --action-icon-hover: ${m.accent};
          --action-icon-active: ${m.fg-main};
          --icon-disabled: ${m.bg-active};

          --accent: ${m.accent};
          --accent-overlay: ${m.fg-alt};
          --accent-02: ${m.rgba m.selected 0.5};
          --primary: ${m.blue-warmer};
          --primary-hover: ${m.blue};
          --primary-active: ${m.fg-alt};
          --primary-button: ${m.blue-warmer};
          --primary-button-hover: ${m.blue};
          --secondary: ${m.accent};
          --secondary-hover: ${m.accent3};
          --secondary-button: ${m.accent};
          --secondary-button-overlay: ${m.fg-alt};
          --play-button: ${m.green};
          --install-button: ${m.blue-warmer};
          --install-button-hover: ${m.blue};
          --download-button: ${m.blue-warmer};
          --download-button-overlay: ${m.blue};
          --disabled-button: ${m.bg-inactive};
          --disabled-button-overlay: ${m.bg-active};
          --button-stroke: ${m.accent};
          --link-highlight: ${m.accent};

          --success: ${m.green};
          --success-hover: ${m.green-intense};
          --success-button: ${m.green};
          --status-success: ${m.green};
          --status-success-hover: ${m.green-intense};
          --danger: ${m.red};
          --danger-hover: ${m.red-intense};
          --status-danger: ${m.red};
          --status-danger-hover: ${m.red-intense};
          --warning: ${m.yellow-warmer};
          --warning-hover: ${m.yellow};
          --status-warning: ${m.yellow-warmer};
          --status-warning-hover: ${m.yellow};
          --status-info: ${m.cyan};
          --status-info-hover: ${m.cyan-warmer};
          --cancel-button: ${m.yellow-warmer};
          --cancel-button-overlay: ${m.yellow};
          --stop-button: ${m.red};

          --anticheat-denied: ${m.red};
          --anticheat-broken: ${m.yellow-warmer};
          --anticheat-running: ${m.blue-warmer};
          --anticheat-supported: ${m.green};
          --anticheat-planned: ${m.accent};
        }

        /* Heroic's App.css overrides these custom properties directly on .Sidebar
           and .Sidebar__item, so override at matching element specificity. */
        body.modus-vivendi-tinted .Sidebar {
          --sidebar-background: ${m.bg-main};
          --sidebar-divider-color: ${m.bg-inactive};
        }

        body.modus-vivendi-tinted .Sidebar .Sidebar__item {
          --sidebar-item-inactive-text-color: ${m.fg-dim};
          --sidebar-hover-text-color: ${m.fg-main};
          --sidebar-item-active-text-color: ${m.on-selected};
          --sidebar-active-item-background: ${m.selected};
        }

        body.modus-vivendi-tinted code,
        body.modus-vivendi-tinted pre,
        body.modus-vivendi-tinted .log-box,
        body.modus-vivendi-tinted .progressDialog.log-box {
          font-family: "${style.font}", monospace;
        }
      '';
    };

    # Seed Heroic's GlobalConfig (`config.json` -> `defaultSettings.customThemesPath`)
    # and electron-store (`store/config.json` -> `theme`), preserving all user keys.
    home.activation.heroicModus = lib.hm.dag.entryAfter ["writeBoundary"] ''
      cfg=${lib.escapeShellArg heroicConfig}
      cfgDir=${lib.escapeShellArg heroicDir}
      themesDir=${lib.escapeShellArg heroicThemesDir}
      storeCfg=${lib.escapeShellArg heroicStoreConfig}
      storeDir=${lib.escapeShellArg heroicStoreDir}
      defaultWinePrefix=${lib.escapeShellArg "${config.home.homeDirectory}/Games/Heroic/Prefixes/shared"}
      defaultInstallPath=${lib.escapeShellArg "${config.home.homeDirectory}/Games/Heroic"}
      defaultWinePrefixRoot=${lib.escapeShellArg "${config.home.homeDirectory}/Games/Heroic/Prefixes"}

      if [ -n "''${DRY_RUN_CMD:-}" ]; then
        echo "Would configure Heroic customThemesPath and Modus Vivendi Tinted theme"
      elif ${pkgs.procps}/bin/pgrep -x heroic >/dev/null 2>&1 \
        || ${pkgs.procps}/bin/pgrep -f 'heroic/resources/app\.asar' >/dev/null 2>&1; then
        echo "warning: Heroic is running; close it and activate again to update its theme config" >&2
      else
        patch_json() {
          target="$1"
          dir="$2"
          shift 2
          ${pkgs.coreutils}/bin/mkdir -p "$dir"
          tmp="$(${pkgs.coreutils}/bin/mktemp "$dir/.config.XXXXXX")"
          if [ -f "$target" ]; then
            ${pkgs.jq}/bin/jq "$@" "$target" > "$tmp"
            ${pkgs.coreutils}/bin/chmod --reference="$target" "$tmp"
          else
            ${pkgs.jq}/bin/jq -n "$@" > "$tmp"
            ${pkgs.coreutils}/bin/chmod 600 "$tmp"
          fi
          if [ -f "$target" ] && ${pkgs.diffutils}/bin/cmp -s "$target" "$tmp"; then
            ${pkgs.coreutils}/bin/rm -f "$tmp"
          else
            ${pkgs.coreutils}/bin/mv "$tmp" "$target"
          fi
        }

        # Preserve winePrefix when seeding config.json before Heroic's first run,
        # since GlobalConfigV0.getSettings() spreads `winePrefix` explicitly.
        ${pkgs.coreutils}/bin/mkdir -p "$defaultWinePrefixRoot"
        patch_json "$cfg" "$cfgDir" \
          --arg themesDir "$themesDir" \
          --arg defaultInstallPath "$defaultInstallPath" \
          --arg defaultWinePrefixRoot "$defaultWinePrefixRoot" \
          --arg defaultWinePrefix "$defaultWinePrefix" \
          '.version = (.version // "v0")
           | .defaultSettings = ((.defaultSettings // {})
             | .customThemesPath = $themesDir
             | .useGameMode = true
             | if has("defaultInstallPath") then . else .defaultInstallPath = $defaultInstallPath end
             | if has("defaultWinePrefix") then . else .defaultWinePrefix = $defaultWinePrefixRoot end
             | if has("winePrefix") then . else .winePrefix = $defaultWinePrefix end)'

        patch_json "$storeCfg" "$storeDir" \
          '.theme = "modus-vivendi-tinted.css"'
      fi
    '';

    # Prism Launcher uses Qt6 via qt6ct (`ApplicationTheme=system` -> ModusVivendiTinted);
    # seed `breeze_dark` icons so dark-background glyphs stay legible on `#0d0e1c`.
    home.activation.prismLauncherModus = lib.hm.dag.entryAfter ["writeBoundary"] ''
      prismCfg=${lib.escapeShellArg prismCfg}
      prismDir="$(${pkgs.coreutils}/bin/dirname "$prismCfg")"

      if [ -n "''${DRY_RUN_CMD:-}" ]; then
        echo "Would configure Prism Launcher system theme and dark icon pack"
      elif ${pkgs.procps}/bin/pgrep -x prismlauncher >/dev/null 2>&1; then
        echo "warning: Prism Launcher is running; close it and activate again to update its theme config" >&2
      else
        ${pkgs.coreutils}/bin/mkdir -p "$prismDir"
        ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$prismCfg" --group General --key ApplicationTheme system
        ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$prismCfg" --group General --key IconTheme breeze_dark
      fi
    '';
  };
}
