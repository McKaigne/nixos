{
  flake.modules.nixos.openrgb = {pkgs, ...}: let
    # Run OpenRGB directly with --noautoconnect instead of hosting a resident
    # root SDK server on 127.0.0.1:6742.
    setSpectrumScript = pkgs.writeShellScript "openrgb-colorspectrum" ''
      set -euo pipefail
      openrgb="${pkgs.openrgb}/bin/openrgb"
      cfg_dir="''${RUNTIME_DIRECTORY:-/tmp/openrgb-colorspectrum}"

      sleep 1
      devices_out=""
      for _ in $(seq 1 10); do
        if devices_out="$("$openrgb" --noautoconnect --config "$cfg_dir" -ld 2>/dev/null)" && [ -n "$devices_out" ]; then
          break
        fi
        sleep 1
      done

      [ -n "$devices_out" ] || exit 0

      cur_id=""
      cur_mode=""
      has_dled=0

      apply_dev() {
        [ -n "$cur_id" ] && [ -n "$cur_mode" ] || return 0
        if [ "$has_dled" -eq 1 ]; then
          "$openrgb" --noautoconnect --config "$cfg_dir" -d "$cur_id" \
            -z 0 -sz 60 -z 1 -sz 60 -m "$cur_mode" || true
        else
          "$openrgb" --noautoconnect --config "$cfg_dir" -d "$cur_id" \
            -m "$cur_mode" || true
        fi
      }

      while IFS= read -r line; do
        case "$line" in
          [0-9]*:*)
            apply_dev
            cur_id="''${line%%:*}"
            cur_mode=""
            has_dled=0
            ;;
          *"Modes:"*)
            for candidate in "Color Cycle" "Spectrum Cycle" "Spectrum" "Rainbow"; do
              if printf '%s\n' "$line" | ${pkgs.gnugrep}/bin/grep -Fq "$candidate"; then
                cur_mode="$candidate"
                break
              fi
            done
            ;;
          *"Zones:"*)
            if printf '%s\n' "$line" | ${pkgs.gnugrep}/bin/grep -Fq "D_LED1"; then
              has_dled=1
            fi
            ;;
        esac
      done <<LIST_EOF
      $devices_out
      LIST_EOF
      apply_dev
    '';

    resumeScript = pkgs.writeShellScript "openrgb-resume" ''
      set -euo pipefail
      sleep 2
      ${pkgs.systemd}/bin/systemctl restart openrgb-colorspectrum.service
    '';
  in {
    # Replace services.hardware.openrgb's hardware plumbing without enabling its
    # unauthenticated root --server daemon; udev rules preserve uaccess on /dev/i2c-*.
    boot.kernelModules = ["i2c-dev" "i2c-piix4"];
    environment.systemPackages = [pkgs.openrgb];
    services.udev.packages = [pkgs.openrgb];

    systemd.services.openrgb-colorspectrum = {
      description = "Set all OpenRGB devices to Color Cycle / Spectrum";
      after = ["systemd-modules-load.service"];
      wantedBy = ["multi-user.target"];
      serviceConfig = {
        Type = "oneshot";
        RuntimeDirectory = "openrgb-colorspectrum";
        Environment = ["HOME=/run/openrgb-colorspectrum"];
        PrivateNetwork = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        NoNewPrivileges = true;
        ExecStart = setSpectrumScript;
      };
    };

    systemd.services.openrgb-resume = {
      description = "Re-apply OpenRGB Color Cycle after system resume";
      after = ["post-resume.target"];
      wantedBy = ["post-resume.target"];
      serviceConfig = {
        Type = "oneshot";
        PrivateNetwork = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        NoNewPrivileges = true;
        ExecStart = resumeScript;
      };
    };
  };
}
