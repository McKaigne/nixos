{
  flake.modules.homeManager."desktop-umbriel" = {
    config,
    pkgs,
    lib,
    ...
  }: let
    noctalia = lib.getExe pkgs.noctalia;
    umbriel = lib.getExe config.programs.umbriel.package;

    # Watch Umbriel's window focus stream and auto-switch Kanata's active layer
    # (localhost TCP IPC) when a game window is focused. Does not touch Umbriel
    # submaps, so all compositor `Mod+*` binds remain active.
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
          if not win:
              return None
          app_id = win.get("app_id") or ""
          if app_id == "steam_app_1422450":
              return "deadlock"
          if is_game_window(win):
              return "gaming"
          return None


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
              [UMBRIEL, "subscribe", "windows"],
              stdout=subprocess.PIPE,
              text=True,
              bufsize=1,
          )
          last_layer = None
          try:
              for line in proc.stdout:
                  line = line.strip()
                  if not line:
                      continue
                  try:
                      msg = json.loads(line)
                  except json.JSONDecodeError:
                      continue
                  if msg.get("event") != "windows":
                      continue
                  active = next(
                      (w for w in msg.get("data", []) if w.get("active")),
                      None,
                  )
                  target = layer_for_window(active) or "base"
                  if target == last_layer:
                      continue
                  set_kanata_layer(target)
                  last_layer = target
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
        Description = "Auto-switch Kanata gaming layer on game focus";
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
