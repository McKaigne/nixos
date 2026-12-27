{
  modules.nixos.reaper = {pkgs, ...}: let
    # Wrap REAPER with pw-jack so JACK routing works via PipeWire without
    # enabling services.pipewire.jack.enable globally.
    reaperWrapped = pkgs.symlinkJoin {
      name = "reaper-pw-jack";
      paths = [pkgs.reaper];
      nativeBuildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram "$out/bin/reaper" \
          --prefix LD_LIBRARY_PATH : "${pkgs.pipewire.jack}/lib"
      '';
    };
  in {
    environment.systemPackages = [reaperWrapped];
  };
}
