{
  modules.homeManager."desktop-umbriel" = {
    programs.umbriel.settings = {
      effects = {
        border = "";
        window = "";
        screen = "";
        cursor = "";
        max_fps = 0;
        # Render crisp-glass and unfocused-darken in screenshots/captures without
        # affecting `block_capture = true` privacy rules.
        in_capture = true;
      };

      animation = {
        enabled = true;
        duration_ms = 195;
        curve = "cinematic";

        beziers = {
          cinematic = [
            0.16
            0.84
            0.24
            1.0
          ];
          window_flow = [
            0.20
            0.75
            0.25
            1.0
          ];
          workspace_flow = [
            0.20
            0.80
            0.24
            1.0
          ];
        };

        springs.apparition = {
          damping = 1.0;
          stiffness = 240;
        };

        windows_in = {
          enabled = true;
          effect = "";
          curve = "apparition";
        };

        windows_out = {
          enabled = true;
          effect = "";
          duration_ms = 165;
          curve = "easeoutcubic";
        };

        windows_move = {
          enabled = true;
          effect = "";
          duration_ms = 195;
          curve = "window_flow";
        };

        workspaces = {
          enabled = true;
          effect = "";
          duration_ms = 225;
          curve = "workspace_flow";
        };

        overview = {
          enabled = true;
          effect = "";
          duration_ms = 280;
          curve = "cinematic";
          workspace_curve = "workspace_flow";
        };

        scratchpad = {
          enabled = true;
          effect = "";
          duration_ms = 215;
          curve = "easeinoutcubic";
          dim = 0.0; # nothing darkens, so a screen share never shows the pad opening
          blur = false;
        };

        border = {
          enabled = false;
          effect = "";
        };

        layers = {
          enabled = true;
          effect = "";
          duration_ms = 175;
          curve = "easeoutcubic";
        };

        # Unfocused windows are darkened by a shader in rules.nix instead,
        # since this fades whole windows, text included.
        dim_unfocused = {
          enabled = false;
          effect = "";
        };
      };
    };
  };
}
