{
  flake.modules.nixos.blender = {
    config,
    pkgs,
    ...
  }: {
    # ROCm builds for Cycles on AMD GPUs (hyde); plain Blender elsewhere.
    environment.systemPackages = [
      (
        if builtins.elem "amdgpu" config.services.xserver.videoDrivers
        then pkgs.pkgsRocm.blender
        else pkgs.blender
      )
    ];
  };
}
