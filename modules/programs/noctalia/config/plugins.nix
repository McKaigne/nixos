{
  flake.modules.homeManager."noctalia" = {pkgs, ...}: {
    xdg.configFile."noctalia/50-plugins.toml".source = (pkgs.formats.toml {}).generate "50-plugins.toml" {
      "plugins" = {
        # No automatic remote plugin fetches or updates; explicit empty source
        # overrides Noctalia's default community git catalog.
        "auto_update" = "none";
        # Mod+/ uses Umbriel's built-in cheatsheet.
        "enabled" = [];
        "source" = [];
      };
    };
  };
}
