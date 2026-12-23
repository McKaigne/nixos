{
  flake.modules.homeManager."desktop-umbriel" = {
    config,
    pkgs,
    lib,
    ...
  }: let
    noctalia = lib.getExe pkgs.noctalia;
    umbriel = lib.getExe config.programs.umbriel.package;

    # Watch Umbriel's window/submap streams and switch both Umbriel `submap[gaming]`
    # and Kanata's active layer (localhost TCP IPC) when a game window is active,
    # keeping manual `Mod+K` toggles on the same window in lockstep.
    gamingSubmapWatcher = pkgs.writers.writePython3 "umbriel-gaming-submap" {flakeIgnore = ["E501"];} ''
      import json
      import socket
      import subprocess
      import sys

      UMBRIEL = ${builtins.toJSON umbriel}
      # Matches `kanata-ansi` (5829) and `kanata-alice` (5830) in modules/system/kanata.nix.
      KANATA_PORTS = (5829, 5830)


      def is_game_window(win):
          if not win:
              return False
          app_id = win.get("app_id") or ""
          return any((
              win.get("content_type") == "game",
              win.get("xdg_tag") == "proton-game",
              app_id.startswith("steam_app_"),
              app_id == "gamescope",
              app_id.startswith("Minecraft"),
          ))


      def layer_for_window(win):
          # Extend here with per-game `app_id` overrides when adding custom game layers.
          if is_game_window(win):
              return "gaming"
          return None


      def get_submap():
          res = subprocess.run(
              [UMBRIEL, "submap"], capture_output=True, text=True, check=False
          )
          return res.stdout.strip()


      def set_submap(name):
          subprocess.run([UMBRIEL, "msg", "submap", name], check=False)


      def set_kanata_layer(layer):
          payload = (json.dumps({"ChangeLayer": {"new": layer}}) + "\n").encode()
          for port in KANATA_PORTS:
              try:
                  with socket.create_connection(("127.0.0.1", port), timeout=0.5) as sock:
                      sock.sendall(payload)
              except OSError:
                  # Offline keyboard daemon or not yet started; ignore quietly.
                  pass


      def main():
          proc = subprocess.Popen(
              [UMBRIEL, "subscribe", "windows,submap"],
              stdout=subprocess.PIPE,
              text=True,
              bufsize=1,
          )
          current_submap = get_submap() or None
          last_window_layer = None
          last_kanata_layer = None

          def sync_kanata(layer):
              nonlocal last_kanata_layer
              if layer != last_kanata_layer:
                  set_kanata_layer(layer)
                  last_kanata_layer = layer

          try:
              for line in proc.stdout:
                  line = line.strip()
                  if not line:
                      continue
                  try:
                      msg = json.loads(line)
                  except json.JSONDecodeError:
                      continue
                  event = msg.get("event")
                  if event == "submap":
                      current_submap = msg.get("data")
                      if current_submap == "gaming":
                          sync_kanata(last_window_layer or "gaming")
                      else:
                          sync_kanata("base")
                  elif event == "windows":
                      active = next(
                          (w for w in msg.get("data", []) if w.get("active")),
                          None,
                      )
                      win_layer = layer_for_window(active)
                      if win_layer == last_window_layer:
                          continue
                      last_window_layer = win_layer
                      if win_layer is not None:
                          if current_submap is None:
                              set_submap("gaming")
                          sync_kanata(win_layer)
                      else:
                          if current_submap == "gaming":
                              set_submap("reset")
                          sync_kanata("base")
          finally:
              proc.terminate()
              try:
                  proc.wait(timeout=2)
              except subprocess.TimeoutExpired:
                  proc.kill()
          return proc.returncode or 0


      if __name__ == "__main__":
          sys.exit(main())
    '';
  in {
    programs.umbriel.settings.general.autostart = [
      noctalia
    ];

    systemd.user.services.umbriel-gaming-submap = {
      Unit = {
        Description = "Auto-toggle Umbriel gaming submap and Kanata gaming layer on game focus";
        After = ["graphical-session.target"];
        PartOf = ["graphical-session.target"];
      };
      Service = {
        ExecStart = "${gamingSubmapWatcher}";
        Restart = "on-failure";
        RestartSec = 2;
      };
      Install.WantedBy = ["graphical-session.target"];
    };
  };
}
