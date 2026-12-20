{config, ...}: let
  flakeConfig = config;
in {
  flake.modules.nixos.blender = {
    config,
    pkgs,
    ...
  }: {
    home-manager.sharedModules = [flakeConfig.flake.modules.homeManager.blender];
    # ROCm builds for Cycles on AMD GPUs (hyde); plain Blender elsewhere.
    environment.systemPackages = [
      (
        if builtins.elem "amdgpu" config.services.xserver.videoDrivers
        then pkgs.pkgsRocm.blender
        else pkgs.blender
      )
    ];
  };

  flake.modules.homeManager.blender = {
    lib,
    pkgs,
    osConfig ? null,
    ...
  }: let
    m = import ../appearance/_modus.nix;
    blenderPkg =
      if osConfig != null && builtins.elem "amdgpu" (osConfig.services.xserver.videoDrivers or [])
      then pkgs.pkgsRocm.blender
      else pkgs.blender;
    blenderVer = lib.versions.majorMinor blenderPkg.version;
    themeXml = import ./_blender_theme.nix m;
    startupPy = ''
      """Apply the Modus Vivendi Tinted theme preset on Blender startup."""

      import os
      import bpy


      def _apply_theme():
          if not hasattr(bpy.types, "USERPREF_MT_interface_theme_presets"):
              return
          for path in bpy.utils.preset_paths("interface_theme"):
              preset = os.path.join(path, "Modus_Vivendi_Tinted.xml")
              if os.path.isfile(preset):
                  prefs = bpy.context.preferences
                  was_dirty = prefs.is_dirty
                  bpy.ops.script.execute_preset(
                      filepath=preset,
                      menu_idname="USERPREF_MT_interface_theme_presets",
                  )
                  prefs.is_dirty = was_dirty
                  return


      def register():
          _apply_theme()


      def unregister():
          pass
    '';
  in {
    xdg.configFile = {
      "blender/${blenderVer}/scripts/presets/interface_theme/Modus_Vivendi_Tinted.xml".text = themeXml;
      "blender/${blenderVer}/scripts/startup/modus_vivendi_tinted.py".text = startupPy;
    };
  };
}
