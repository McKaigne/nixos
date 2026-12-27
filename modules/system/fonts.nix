let
  style = import ../appearance/_style.nix;
in {
  modules.nixos.base = {pkgs, ...}: let
    # Bake Lilex ss01, ss02, cv01, cv02, cv09, cv11, cv13, cv15 into calt (and
    # cv01/cv02 directly into cmap + calt coverages) so HarfBuzz/Pango/Emacs
    # apply all selected alternates and ligatures consistently by default.
    lilex-custom = pkgs.runCommand "lilex-custom-${pkgs.lilex.version}" {
      nativeBuildInputs = [(pkgs.python3.withPackages (p: [p.fonttools]))];
    } ''
      mkdir -p $out/share/fonts/opentype
      python3 - "${pkgs.lilex}/share/fonts/opentype" "$out/share/fonts/opentype" << 'EOF'
      import glob, os, sys
      from fontTools.ttLib import TTFont

      src_dir, dst_dir = sys.argv[1], sys.argv[2]
      want_order = ("ss01", "ss02", "cv01", "cv02", "cv09", "cv11", "cv13", "cv15")

      def iter_coverages(subtable):
          for attr in ("Coverage", "BacktrackCoverage", "InputCoverage", "LookAheadCoverage"):
              val = getattr(subtable, attr, None)
              if isinstance(val, list):
                  for cov in val:
                      if cov is not None:
                          yield cov
              elif val is not None:
                  yield val

      for src in sorted(glob.glob(f"{src_dir}/Lilex-*.otf")):
          font = TTFont(src)
          if "GSUB" in font:
              gsub = font["GSUB"].table
              lookups = gsub.LookupList.Lookup

              extra = []
              for tag in want_order:
                  for fr in gsub.FeatureList.FeatureRecord:
                      if fr.FeatureTag == tag:
                          for idx in fr.Feature.LookupListIndex:
                              if idx not in extra:
                                  extra.append(idx)

              calt_lookups = []
              for fr in gsub.FeatureList.FeatureRecord:
                  if fr.FeatureTag == "calt":
                      for idx in extra:
                          if idx not in fr.Feature.LookupListIndex:
                              fr.Feature.LookupListIndex.append(idx)
                      for idx in fr.Feature.LookupListIndex:
                          if idx not in calt_lookups:
                              calt_lookups.append(idx)

              # Bake cv01 ('a' -> 'a.alt01') and cv02 ('g' -> 'g.alt01') into cmap
              # so standalone characters in Emacs resolve with zero overhead, and
              # mirror those alternates inside calt context coverages (e.g. 0xa).
              cv_map = {}
              for fr in gsub.FeatureList.FeatureRecord:
                  if fr.FeatureTag in ("cv01", "cv02"):
                      for idx in fr.Feature.LookupListIndex:
                          for st in lookups[idx].SubTable:
                              if hasattr(st, "mapping"):
                                  cv_map.update(st.mapping)

              if cv_map and "cmap" in font:
                  for table in font["cmap"].tables:
                      for cp, glyph in list(table.cmap.items()):
                          if glyph in cv_map:
                              table.cmap[cp] = cv_map[glyph]
                  for idx in calt_lookups:
                      for st in lookups[idx].SubTable:
                          for cov in iter_coverages(st):
                              additions = [cv_map[g] for g in cov.glyphs if g in cv_map and cv_map[g] not in cov.glyphs]
                              if additions:
                                  cov.glyphs.extend(additions)

          # Drop Lilex's undersized U+25CB ('○', 0.525 em, zero GSUB refs) so
          # terminals fall back uniformly to Noto Sans Math for all five
          # geoline geometric mode symbols (`○ △ ◇ ⬠ ⬡`).
          if "cmap" in font:
              for table in font["cmap"].tables:
                  table.cmap.pop(0x25CB, None)

          font.save(os.path.join(dst_dir, os.path.basename(src)))
      EOF
    '';

    # Exclude IBM Plex Mono so Lilex remains the sole code and monospace font.
    ibm-plex-ui = pkgs.runCommand "ibm-plex-ui-${pkgs.ibm-plex.version}" {} ''
      mkdir -p $out/share/fonts/opentype
      cp -L \
        ${pkgs.ibm-plex}/share/fonts/opentype/IBMPlexSans-*.otf \
        ${pkgs.ibm-plex}/share/fonts/opentype/IBMPlexSerif-*.otf \
        ${pkgs.ibm-plex}/share/fonts/opentype/IBMPlexSansCondensed-*.otf \
        $out/share/fonts/opentype/
    '';
  in {
    fonts.packages = with pkgs; [
      lilex-custom
      ibm-plex-ui
      nerd-fonts.symbols-only
      noto-fonts
      noto-fonts-color-emoji
      noto-fonts-cjk-sans
    ];

    fonts.fontconfig = {
      antialias = true;
      hinting = {
        enable = true;
        style = "slight";
        autohint = false;
      };
      subpixel = {
        rgba = "rgb";
        lcdfilter = "default";
      };
      defaultFonts = {
        sansSerif = [style.sansFont "Noto Sans"];
        serif = [style.serifFont "Noto Serif"];
        monospace = [style.font "Symbols Nerd Font Mono"];
        emoji = ["Noto Color Emoji"];
      };
      localConf = ''
        <?xml version="1.0"?>
        <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
        <fontconfig>
          <match target="font">
            <test name="family" compare="eq">
              <string>Lilex</string>
            </test>
            <edit name="fontfeatures" mode="append">
              <string>calt</string>
              <string>ss01</string>
              <string>ss02</string>
              <string>cv01</string>
              <string>cv02</string>
              <string>cv09</string>
              <string>cv11</string>
              <string>cv13</string>
              <string>cv15</string>
            </edit>
          </match>
        </fontconfig>
      '';
    };
  };
}
