{
  modules.homeManager."btop" = {
    pkgs,
    lib,
    config,
    ...
  }: let
    m = import ../../appearance/_modus.nix;
    converge = import ../../lib/_converge.nix {inherit pkgs lib;};
    gradient = name: start: mid: end: ''
      theme[${name}_start]="${start}"
      theme[${name}_mid]="${mid}"
      theme[${name}_end]="${end}"
    '';
  in {
    home.packages = [pkgs.btop];

    # Modus Vivendi Tinted: meters run cool to warm, temperatures green to red.
    xdg.configFile."btop/themes/modus-vivendi-tinted.theme".text =
      ''
        theme[main_bg]="${m.bg-main}"
        theme[main_fg]="${m.fg-main}"
        theme[title]="${m.fg-main}"
        theme[hi_fg]="${m.accent}"
        theme[selected_bg]="${m.selected}"
        theme[selected_fg]="${m.on-selected}"
        theme[inactive_fg]="${m.fg-dim}"
        theme[graph_text]="${m.fg-dim}"
        theme[meter_bg]="${m.bg-inactive}"
        theme[proc_misc]="${m.accent3}"
        theme[cpu_box]="${m.border}"
        theme[mem_box]="${m.border}"
        theme[net_box]="${m.border}"
        theme[proc_box]="${m.border}"
        theme[div_line]="${m.bg-inactive}"
      ''
      + gradient "temp" m.green m.yellow-warmer m.red
      + gradient "cpu" m.cyan-cooler m.blue-warmer m.magenta-cooler
      + gradient "free" m.green-cooler m.green m.green-warmer
      + gradient "cached" m.blue-cooler m.blue m.blue-warmer
      + gradient "available" m.yellow-cooler m.yellow-warmer m.yellow
      + gradient "used" m.magenta-warmer m.red-cooler m.red
      + gradient "download" m.blue-cooler m.blue-warmer m.magenta-cooler
      + gradient "upload" m.green-cooler m.cyan-cooler m.cyan-warmer
      + gradient "process" m.cyan-cooler m.blue-warmer m.magenta-cooler;

    # btop rewrites btop.conf itself, so converge only the two theme keys
    # while keeping btop.conf writable.
    home.activation.btopGlass = lib.hm.dag.entryAfter ["writeBoundary"] (
      converge.keyVal {
        path = "${config.xdg.configHome}/btop/btop.conf";
        pairs = {
          color_theme = ''"modus-vivendi-tinted"'';
          theme_background = "False";
        };
        label = "btop config";
      }
    );
  };
}
