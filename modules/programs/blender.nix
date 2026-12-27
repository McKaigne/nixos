{config, ...}: let
  flakeConfig = config;
  pickBlender = pkgs: drivers:
    if builtins.elem "amdgpu" drivers
    then pkgs.pkgsRocm.blender
    else pkgs.blender;
in {
  modules.nixos.blender = {
    config,
    pkgs,
    ...
  }: {
    home-manager.sharedModules = [flakeConfig.modules.homeManager.blender];
    # ROCm builds for Cycles on AMD GPUs (hyde); plain Blender elsewhere.
    environment.systemPackages = [(pickBlender pkgs config.services.xserver.videoDrivers)];
  };

  modules.homeManager.blender = {
    lib,
    pkgs,
    osConfig ? null,
    ...
  }: let
    m = import ../appearance/_modus.nix;
    blenderPkg = pickBlender pkgs (
      if osConfig != null
      then osConfig.services.xserver.videoDrivers or []
      else []
    );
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
