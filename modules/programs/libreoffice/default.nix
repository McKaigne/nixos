{config, ...}: let
  flakeConfig = config;
in {
  # Qt6 LibreOffice backend inherits qt6ct's Fusion + ModusVivendiTinted palette
  # and QSS automatically; Umbriel's rules.nix applies `crisp-glass` for exact
  # 1:1 frosted-glass parity with Foot.
  modules.nixos.libreoffice = {pkgs, ...}: {
    home-manager.sharedModules = [flakeConfig.modules.homeManager.libreoffice];
    environment.systemPackages = [pkgs.libreoffice-qt];
  };

  modules.homeManager.libreoffice = {
    config,
    lib,
    pkgs,
    ...
  }: let
    m = import ../../appearance/_modus.nix;
    xcuPath = "${config.xdg.configHome}/libreoffice/4/user/registrymodifications.xcu";

    # Idempotently merge Modus Vivendi Tinted entries into registrymodifications.xcu
    # without overwriting unrelated user preferences.
    applyModus = pkgs.writeScript "libreoffice-modus.py" ''
      #!${pkgs.python3}/bin/python3
      import os
      import sys
      import tempfile
      import xml.etree.ElementTree as ET

      OOR = "http://openoffice.org/2001/registry"
      XS = "http://www.w3.org/2001/XMLSchema"
      XSI = "http://www.w3.org/2001/XMLSchema-instance"
      ET.register_namespace("oor", OOR)
      ET.register_namespace("xs", XS)
      ET.register_namespace("xsi", XSI)

      path = sys.argv[1]
      os.makedirs(os.path.dirname(path), exist_ok=True)

      if os.path.exists(path) and os.path.getsize(path) > 0:
          tree = ET.parse(path)
          root = tree.getroot()
      else:
          root = ET.Element(f"{{{OOR}}}items")
          tree = ET.ElementTree(root)

      def set_prop(oor_path, prop_name, value):
          for item in root.findall(f"{{{OOR}}}item"):
              if item.get(f"{{{OOR}}}path") == oor_path:
                  for prop in item.findall("prop"):
                      if prop.get(f"{{{OOR}}}name") == prop_name:
                          val = prop.find("value")
                          if val is None:
                              val = ET.SubElement(prop, "value")
                          val.text = str(value)
                          return
          item = ET.SubElement(root, f"{{{OOR}}}item", {f"{{{OOR}}}path": oor_path})
          prop = ET.SubElement(item, "prop", {f"{{{OOR}}}name": prop_name, f"{{{OOR}}}op": "fuse"})
          val = ET.SubElement(prop, "value")
          val.text = str(value)

      # Dark UI mode + bundled dark SVG icon theme
      set_prop("/org.openoffice.Office.Common/Appearance", "ApplicationAppearance", "2")
      set_prop("/org.openoffice.Office.Common/Appearance", "UseOnlyWhiteDocBackground", "false")
      set_prop("/org.openoffice.Office.Common/Misc", "SymbolStyle", "breeze_dark_svg")

      # Custom Modus Vivendi Tinted color scheme
      scheme = "ModusVivendiTinted"
      base = f"/org.openoffice.Office.UI/ColorScheme/ColorSchemes/org.openoffice.Office.UI:ColorScheme['{scheme}']"
      set_prop("/org.openoffice.Office.UI/ColorScheme", "CurrentColorScheme", scheme)

      colors = {
          "DocColor": ${toString (m.dec m.bg-main)},
          "AppBackground": ${toString (m.dec m.bg-main)},
          "Shadow": ${toString (m.dec m.bg-main)},
          "FontColor": ${toString (m.dec m.fg-main)},
          "Links": ${toString (m.dec m.accent)},
          "LinksVisited": ${toString (m.dec m.accent3)},
          "CalcGrid": ${toString (m.dec m.bg-inactive)},
          "WriterTextGrid": ${toString (m.dec m.bg-inactive)},
          "TableBoundaries": ${toString (m.dec m.bg-active)},
          "DocBoundaries": ${toString (m.dec m.bg-active)},
      }
      for group, dec in colors.items():
          set_prop(f"{base}/{group}", "Color", dec)

      target_dir = os.path.dirname(path) or "."
      fd, tmp = tempfile.mkstemp(prefix=".registrymodifications.", dir=target_dir)
      try:
          with os.fdopen(fd, "wb") as f:
              tree.write(f, encoding="UTF-8", xml_declaration=True)
          if os.path.exists(path):
              os.chmod(tmp, os.stat(path).st_mode & 0o777)
          else:
              os.chmod(tmp, 0o644)
          os.replace(tmp, path)
      except Exception:
          if os.path.exists(tmp):
              os.unlink(tmp)
          raise
    '';
  in {
    home.activation.libreofficeModus = lib.hm.dag.entryAfter ["writeBoundary"] ''
      if [ -n "''${DRY_RUN_CMD:-}" ]; then
        echo "Would configure LibreOffice Modus Vivendi Tinted theme"
      elif ${pkgs.procps}/bin/pgrep -x soffice.bin >/dev/null 2>&1; then
        echo "warning: LibreOffice is running; close it and activate again to update its theme config" >&2
      else
        ${applyModus} ${lib.escapeShellArg xcuPath}
      fi
    '';
  };
}
