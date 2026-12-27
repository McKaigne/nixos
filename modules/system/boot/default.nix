{inputs, ...}: {
  modules.nixos.base = {lib, ...}: {
    # GRUB for callmenoodles' Space Isolation theme (the Alien: Isolation
    # main menu), in its 1920x1080 variant; os-prober adds a future Windows.
    boot.loader.grub = {
      enable = true;
      efiSupport = true;
      device = "nodev";
      useOSProber = true;
      configurationLimit = 10;
      gfxmodeEfi = "1920x1080";
      theme = "${inputs.space-isolation}/1920x1080";
    };
    boot.loader.efi.canTouchEfiVariables = lib.mkDefault true;

    boot.tmp = {
      useTmpfs = true;
      tmpfsSize = "50%";
    };

    zramSwap = {
      enable = true;
      algorithm = "zstd";
      memoryPercent = 50;
    };

    boot.kernel.sysctl = {
      "vm.swappiness" = lib.mkDefault 180;
      "vm.watermark_boost_factor" = lib.mkDefault 0;
      "vm.watermark_scale_factor" = lib.mkDefault 125;
      "vm.page-cluster" = lib.mkDefault 0;
      "fs.inotify.max_user_watches" = 1048576;
      "fs.inotify.max_user_instances" = 1024;
      # Reject/suppress ICMP redirects, harden eBPF JIT, disable kexec, and block SUID core dumps.
      "net.ipv4.conf.all.accept_redirects" = 0;
      "net.ipv4.conf.default.accept_redirects" = 0;
      "net.ipv4.conf.all.send_redirects" = 0;
      "net.ipv4.conf.default.send_redirects" = 0;
      "net.ipv6.conf.all.accept_redirects" = 0;
      "net.ipv6.conf.default.accept_redirects" = 0;
      "net.core.bpf_jit_harden" = 2;
      "kernel.kexec_load_disabled" = 1;
      "fs.suid_dumpable" = 0;
    };
  };
}
