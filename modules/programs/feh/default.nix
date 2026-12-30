{
  modules.homeManager.feh = {pkgs, ...}: let
    m = import ../../appearance/_modus.nix;
  in {
    home.packages = [pkgs.feh];

    # feh applies the theme named after argv[0] (`feh` for the plain command,
    # also when launched through pcmanfm's feh.desktop), so this is the default
    # theme. Backslash continuations are valid in the themes file. imlib2 loads
    # `.ttf` fonts only (rejects `.otf`), so `--fontpath` uses `truetype/`.
    # Frosted glass comes from Umbriel's `mkCrispGlass` rule in rules.nix.
    xdg.configFile."feh/themes".text = ''
      feh \
        --image-bg "${m.bg-main}" \
        --scale-down \
        --auto-zoom \
        --draw-filename \
        --fontpath ${pkgs.ibm-plex}/share/fonts/truetype \
        --font IBMPlexSans-Regular/12 \
        --title "feh — %f (%u/%l)"
    '';

    # No F-keys; hjkl-style navigation. feh does not check for conflicts, so
    # every default binding that shares a key with a rebinding below is
    # unbound (action with no keys): `h` toggle_pause, `k` toggle_keep_vp,
    # `+`/`-` reload_plus/reload_minus. action_0 keeps Return only, freeing `0`.
    # zoom_in/zoom_out lose their default Up/Down, which scroll instead.
    xdg.configFile."feh/keys".text = ''
      next_img l Right space
      prev_img h Left BackSpace
      scroll_down j Down
      scroll_up k Up
      zoom_in equal plus
      zoom_out minus
      zoom_default 0
      toggle_fullscreen f
      toggle_filenames d
      quit q Escape
      toggle_pause
      toggle_keep_vp
      reload_plus
      reload_minus
      action_0 Return
    '';
  };
}
