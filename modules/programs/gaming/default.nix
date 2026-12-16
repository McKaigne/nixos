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
      lutris
      heroic
      faugus-launcher
      prismlauncher
    ];
  };

  flake.modules.homeManager.gaming = {pkgs, ...}: let
    m = import ../../appearance/_modus.nix;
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

    # Stable runner paths for Lutris/Heroic/Faugus/umu synced with flake updates.
    xdg.dataFile = {
      "proton-runners/dwproton".source = pkgs.dwproton-bin.steamcompattool;
      "proton-runners/proton-ge".source = pkgs.proton-ge-bin.steamcompattool;
      "proton-runners/proton-cachyos".source = pkgs.proton-cachyos-bin.steamcompattool;
    };
  };
}
