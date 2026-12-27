{lib, ...}: {
  # Internal module namespaces shared between flake-parts modules and hosts.
  # Kept off `flake.modules` to avoid the non-standard flake output warning.
  options.modules = {
    nixos = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.deferredModule;
      default = {};
      description = "Internal NixOS modules composed by host definitions.";
    };
    homeManager = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.deferredModule;
      default = {};
      description = "Internal Home Manager modules composed by host and NixOS modules.";
    };
    generic = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.deferredModule;
      default = {};
      description = "Shared modules valid in both NixOS and Home Manager.";
    };
  };

  config = {
    systems = ["x86_64-linux"];
    perSystem = {pkgs, ...}: {formatter = pkgs.alejandra;};
  };
}
