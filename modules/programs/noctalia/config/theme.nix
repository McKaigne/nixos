{
  flake.modules.homeManager."noctalia" = {pkgs, ...}: {
    xdg.configFile."noctalia/60-theme.toml".source = (pkgs.formats.toml {}).generate "60-theme.toml" {
      # Modus Vivendi Tinted, from appearance/_modus.nix (see default.nix). Every app
      # gets its colors from that file in its own module, so Noctalia renders
      # no app templates: the shell is the only thing it colors.
      "theme" = {
        "mode" = "dark";
        "source" = "custom";
        "custom_palette" = "modus-vivendi-tinted";
        "templates" = {
          # Disable builtin/community templates so Noctalia neither writes app
          # files nor fetches the remote catalog from api.noctalia.dev.
          "enable_builtin_templates" = false;
          "builtin_ids" = [];
          "enable_community_templates" = false;
          "community_ids" = [];
        };
      };
    };
  };
}
