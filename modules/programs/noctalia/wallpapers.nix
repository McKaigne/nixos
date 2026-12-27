let
  # One folder at the same path on every machine, synced across hyde and
  # castor (whose home directories differ). Drop images in, no rebuild needed.
  dir = "/var/lib/wallpapers";
in {
  modules.nixos."noctalia" = {config, ...}: {
    systemd.tmpfiles.settings."10-wallpapers".${dir}.d = {
      user = config.workstation.username;
      group = config.users.users.${config.workstation.username}.group;
      mode = "0755";
    };
  };

  modules.homeManager."noctalia" = {
    config,
    lib,
    ...
  }: let
    home = "${config.home.homeDirectory}/library/wallpapers";
    seed = ../../../assets/default-wallpaper.jpg;
  in {
    # ~/library/wallpapers becomes a link to the shared folder: anything
    # already in it moves across (never overwriting), so old paths still
    # resolve through the link. A fresh machine gets the default wallpaper.
    home.activation.seedWallpapers = lib.hm.dag.entryAfter ["writeBoundary"] ''
      if [ -d ${dir} ] && [ -w ${dir} ]; then
        if [ -d ${lib.escapeShellArg home} ] && [ ! -L ${lib.escapeShellArg home} ]; then
          run find ${lib.escapeShellArg home} -mindepth 1 -maxdepth 1 \
            -exec mv -n -t ${dir} {} +
          run rmdir ${lib.escapeShellArg home} 2>/dev/null || true
        fi
        if [ ! -e ${lib.escapeShellArg home} ]; then
          run mkdir -p "$(dirname ${lib.escapeShellArg home})"
          run ln -s ${dir} ${lib.escapeShellArg home}
        fi
        if [ ! -e ${dir}/isekaiJoucho.jpg ]; then
          run install -m 0644 ${seed} ${dir}/isekaiJoucho.jpg
        fi
      fi
    '';
  };
}
