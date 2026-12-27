{
  config,
  lib,
  ...
}: let
  repoRoot = ../..;

  # Build a validation check from a host's enabled xdg.configFile entries
  # matching `prefix` and `suffix`.
  mkConfigCheck = {
    hostName,
    prefix,
    suffix ? ".toml",
    name,
    nativeBuildInputs ? [],
    validator,
  }: let
    host = config.flake.nixosConfigurations.${hostName}.config;
    pkgs = config.flake.nixosConfigurations.${hostName}.pkgs;
    home = host.home-manager.users.${host.workstation.username};
    files =
      lib.filterAttrs (
        path: value:
          value.enable
          && lib.hasPrefix prefix path
          && lib.hasSuffix suffix path
      )
      home.xdg.configFile;
    fixture = pkgs.linkFarm "${name}-config" (lib.mapAttrsToList (path: value: {
      name = lib.removePrefix prefix path;
      path =
        if value.source != null
        then value.source
        else pkgs.writeText (lib.replaceStrings ["/"] ["-"] path) value.text;
    })
    files);
  in
    pkgs.runCommand "${name}-checked" {
      nativeBuildInputs = nativeBuildInputs pkgs home;
    } ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      ${validator fixture}
      touch "$out"
    '';

  mkNoctaliaCheck = hostName:
    mkConfigCheck {
      inherit hostName;
      name = "noctalia-${hostName}";
      prefix = "noctalia/";
      nativeBuildInputs = pkgs: _: [pkgs.noctalia pkgs.gnugrep];
      validator = fixture: ''
        noctalia config validate ${fixture} > diagnostics 2>&1 || {
          cat diagnostics
          exit 1
        }
        cat diagnostics
        if grep -E 'unknown setting|unknown section' diagnostics; then
          exit 1
        fi
      '';
    };

  mkUmbrielCheck = hostName:
    mkConfigCheck {
      inherit hostName;
      name = "umbriel-${hostName}";
      prefix = "umbriel/";
      nativeBuildInputs = _: home: [home.programs.umbriel.package];
      validator = fixture: ''
        umbriel config validate -c ${fixture}/config.toml > diagnostics 2>&1 || {
          cat diagnostics
          exit 1
        }
        cat diagnostics
      '';
    };

  style = import ../appearance/_style.nix;

  mkUmbrielPropertiesCheck = hostName: let
    host = config.flake.nixosConfigurations.${hostName}.config;
    expectedBarWidth = (style.barGeometry host.workstation.screenWidth).barWidth;
    expectedOpacity = style.opacity;
  in
    mkConfigCheck {
      inherit hostName;
      name = "umbriel-properties-${hostName}";
      prefix = "umbriel/";
      nativeBuildInputs = pkgs: _: [pkgs.python3];
      validator = fixture: ''
        python3 - ${fixture}/config.toml ${toString expectedBarWidth} ${toString expectedOpacity} <<'PY'
        import re
        import sys
        import tomllib

        cfg_path = sys.argv[1]
        expected_bar_width = int(float(sys.argv[2]))
        expected_opacity = float(sys.argv[3])

        with open(cfg_path, "rb") as f:
            data = tomllib.load(f)

        errors = []

        # 1. No blocking gaming submap (only `region` submap allowed).
        submaps = set()
        for section_name in ("keybinds", "binds", "keybindings"):
            sec = data.get(section_name, {})
            if isinstance(sec, dict):
                for k in sec.keys():
                    m = re.match(r"^submap\[([^]]+)\],", k)
                    if m:
                        submaps.add(m.group(1))
        for key in data.get("keybind", []):
            if isinstance(key, dict):
                m = re.match(r"^submap\[([^]]+)\],", str(key.get("key", "")))
                if m:
                    submaps.add(m.group(1))
        def walk_submaps(obj):
            if isinstance(obj, dict):
                for k, v in obj.items():
                    if isinstance(k, str):
                        m = re.match(r"^submap\[([^]]+)\]", k)
                        if m:
                            submaps.add(m.group(1))
                    walk_submaps(v)
            elif isinstance(obj, list):
                for item in obj:
                    walk_submaps(item)
        walk_submaps(data)
        bad_submaps = sorted(s for s in submaps if s != "region")
        if bad_submaps:
            errors.append(f"unexpected submap(s): {bad_submaps} (only 'region' allowed)")

        # 2. Borderless appearance.
        appearance = data.get("appearance", {})
        if appearance.get("border_width") != 0:
            errors.append(f"appearance.border_width={appearance.get('border_width')} != 0")
        if appearance.get("outer_border_width") != 0:
            errors.append(f"appearance.outer_border_width={appearance.get('outer_border_width')} != 0")

        # 3. Every focused crisp-glass* rule has a matching unfocused *-darken rule.
        rules = data.get("window_rule", [])
        for r in rules:
            eff = r.get("window_effect")
            if isinstance(eff, str) and eff.startswith("crisp-glass") and not eff.endswith("-darken"):
                match = r.get("match", {})
                app_id = match.get("app_id")
                if match.get("is_focused") is False:
                    errors.append(f"focused effect {eff} unexpectedly has is_focused=false for {app_id}")
                    continue
                if r.get("opacity") != expected_opacity:
                    errors.append(f"{app_id} focused opacity={r.get('opacity')} != {expected_opacity}")
                expected_unfocused = f"{eff}-darken"
                matches = [
                    u for u in rules
                    if u.get("match", {}).get("app_id") == app_id
                    and u.get("match", {}).get("is_focused") is False
                    and u.get("window_effect") == expected_unfocused
                ]
                if not matches:
                    errors.append(f"missing unfocused {expected_unfocused} rule for app_id={app_id}")
                else:
                    for u in matches:
                        if u.get("opacity") != expected_opacity:
                            errors.append(f"{app_id} unfocused opacity={u.get('opacity')} != {expected_opacity}")

        # 4. helium-quicksearch floating geometry matches Noctalia bar width.
        qs_rules = [
            r for r in rules
            if r.get("match", {}).get("app_id") == "^helium-quicksearch$"
            and r.get("match", {}).get("is_focused") is not False
        ]
        if not qs_rules:
            errors.append("missing focused ^helium-quicksearch$ window_rule")
        else:
            qs = qs_rules[0]
            if qs.get("default_floating") is not True:
                errors.append(f"helium-quicksearch default_floating={qs.get('default_floating')} != True")
            if qs.get("default_maximize") is not False:
                errors.append(f"helium-quicksearch default_maximize={qs.get('default_maximize')} != False")
            size = qs.get("default_floating_size_px", {})
            if size.get("width") != expected_bar_width:
                errors.append(
                    f"helium-quicksearch width={size.get('width')} != barWidth={expected_bar_width}"
                )

        if errors:
            for e in errors:
                print(f"FAIL: {e}")
            sys.exit(1)
        print(f"umbriel-properties OK: {cfg_path}")
        PY
      '';
    };

  hydeHost = config.flake.nixosConfigurations.hyde.config;
  hydePkgs = config.flake.nixosConfigurations.hyde.pkgs;
  hydeHome = hydeHost.home-manager.users.${hydeHost.workstation.username};
  castorHost = config.flake.nixosConfigurations.castor.config;
  castorHome = castorHost.home-manager.users.${castorHost.workstation.username};
  system = hydeHost.workstation.system;
  emacsPkg = hydeHome.programs.emacs.finalPackage;

  kanataAnsiFile = hydePkgs.writeText "kanata-ansi-config.kdb" hydeHost.services.kanata.keyboards.ansi.config;
  kanataAliceExecStart = hydeHost.systemd.services.kanata-alice.serviceConfig.ExecStart;

  homeFileToPath = name: value:
    if value.source != null
    then value.source
    else hydePkgs.writeText (lib.replaceStrings ["/"] ["-"] name) value.text;

  themeFiles = let
    xdgMatches =
      lib.filterAttrs (
        path: value:
          value.enable
          && (
            (lib.hasPrefix "darkreader/" path && lib.hasSuffix ".json" path)
            || path == "net.imput.helium/WidevineCdm/latest-component-updated-widevine-cdm"
            || path == "noctalia/palettes/modus-vivendi-tinted.json"
            || lib.hasSuffix "/scripts/presets/interface_theme/Modus_Vivendi_Tinted.xml" path
          )
      )
      hydeHome.xdg.configFile;
    homeMatches =
      lib.filterAttrs (
        path: value:
          value.enable
          && (
            lib.hasSuffix "/chrome/userChrome.css" path
            || lib.hasSuffix "/chrome/userContent.css" path
          )
      )
      hydeHome.home.file;
  in
    hydePkgs.linkFarm "theme-properties-files" (
      (lib.mapAttrsToList (path: value: {
        name = "xdg/${path}";
        path = homeFileToPath path value;
      })
      xdgMatches)
      ++ (lib.mapAttrsToList (path: value: {
        name = "home/${path}";
        path = homeFileToPath path value;
      })
      homeMatches)
    );

  nixosPropsCheck = let
    checkHost = name: hostCfg: homeCfg: let
      nixosCursor = hostCfg.workstation.cursor.package;
      hmCursor = homeCfg.workstation.cursor.package;
      nixosOut = hostCfg.workstation.primaryOutput;
      hmOut = homeCfg.workstation.primaryOutput;
    in
      assert lib.assertMsg (nixosCursor != null) "${name}: nixos workstation.cursor.package is null";
      assert lib.assertMsg (hmCursor != null) "${name}: home-manager workstation.cursor.package is null";
      assert lib.assertMsg (nixosCursor.name == hmCursor.name) "${name}: cursor.package mismatch (${nixosCursor.name} != ${hmCursor.name})";
      assert lib.assertMsg (nixosOut != null) "${name}: nixos workstation.primaryOutput is null";
      assert lib.assertMsg (hmOut != null) "${name}: home-manager workstation.primaryOutput is null";
      assert lib.assertMsg (nixosOut == hmOut) "${name}: primaryOutput mismatch (${nixosOut} != ${hmOut})"; "${name}: cursor=${nixosCursor.name} primaryOutput=${nixosOut}";
    report = lib.concatStringsSep "\n" [
      (checkHost "hyde" hydeHost hydeHome)
      (checkHost "castor" castorHost castorHome)
    ];
  in
    hydePkgs.writeText "nixos-properties-checked" "${report}\n";

  emacsFiles =
    lib.filterAttrs (
      name: value:
        value.enable && lib.hasPrefix "emacs/" name
    )
    hydeHome.xdg.configFile;

  emacsConfig = hydePkgs.linkFarm "geomacs-config" (lib.mapAttrsToList (name: value: {
    name = lib.removePrefix "emacs/" name;
    path =
      if value.source != null
      then value.source
      else hydePkgs.writeText (lib.replaceStrings ["/"] ["-"] name) value.text;
  })
  emacsFiles);

  # Scope the Emacs check source to only README.org, modules/programs/emacs,
  # and the exact paths referenced by README.org [[file:...]] links so
  # unrelated edits never invalidate the Emacs check cache.
  emacsRepoSource = lib.fileset.toSource {
    root = repoRoot;
    fileset = lib.fileset.unions [
      (repoRoot + "/README.org")
      (repoRoot + "/install.sh")
      (repoRoot + "/assets/default-wallpaper.jpg")
      (repoRoot + "/assets/screenshots/01-desktop.jpg")
      (repoRoot + "/assets/screenshots/05-geomacs-gtd.jpg")
      (repoRoot + "/assets/screenshots/07-terminal-cli.jpg")
      (repoRoot + "/assets/screenshots/08-librewolf.jpg")
      (repoRoot + "/assets/screenshots/09-files-media.jpg")
      (repoRoot + "/assets/screenshots/11-spicetify.jpg")
      (repoRoot + "/assets/screenshots/13-overview.jpg")
      (repoRoot + "/assets/screenshots/14-clean.jpg")
      (repoRoot + "/assets/screenshots/workflow-notes.gif")
      (repoRoot + "/assets/screenshots/workflow-programming.gif")
      (repoRoot + "/modules/appearance/_style.nix")
      (repoRoot + "/modules/appearance/cursor")
      (repoRoot + "/modules/appearance/gtk")
      (repoRoot + "/modules/appearance/icons")
      (repoRoot + "/modules/desktops/umbriel")
      (repoRoot + "/modules/hosts/castor")
      (repoRoot + "/modules/hosts/hyde")
      (repoRoot + "/modules/programs/btop")
      (repoRoot + "/modules/programs/cli")
      (repoRoot + "/modules/programs/emacs")
      (repoRoot + "/modules/programs/fish")
      (repoRoot + "/modules/programs/foot")
      (repoRoot + "/modules/programs/helium")
      (repoRoot + "/modules/programs/imv")
      (repoRoot + "/modules/programs/libreoffice")
      (repoRoot + "/modules/programs/librewolf")
      (repoRoot + "/modules/programs/noctalia")
      (repoRoot + "/modules/programs/obs")
      (repoRoot + "/modules/programs/pcmanfm")
      (repoRoot + "/modules/programs/spicetify")
      (repoRoot + "/modules/programs/zathura")
      (repoRoot + "/modules/system/audio.nix")
      (repoRoot + "/modules/system/kanata.nix")
    ];
  };

  emacsCheckScript = emacsRepoSource + "/modules/programs/emacs/scripts/check.el";
in {
  flake.checks.${system} = {
    noctalia-hyde = mkNoctaliaCheck "hyde";
    noctalia-castor = mkNoctaliaCheck "castor";
    umbriel-hyde = mkUmbrielCheck "hyde";
    umbriel-castor = mkUmbrielCheck "castor";
    umbriel-properties-hyde = mkUmbrielPropertiesCheck "hyde";
    umbriel-properties-castor = mkUmbrielPropertiesCheck "castor";
    nixos-properties = nixosPropsCheck;

    kanata-properties =
      hydePkgs.runCommand "kanata-properties-checked" {
        nativeBuildInputs = [hydePkgs.python3 hydePkgs.gawk];
      } ''
        alice_cfg="$(printf '%s\n' ${lib.escapeShellArg kanataAliceExecStart} | awk '{for(i=1;i<=NF;i++) if($i=="--cfg"){print $(i+1); exit}}')"
        test -n "$alice_cfg" && test -r "$alice_cfg"

        python3 - ${kanataAnsiFile} "$alice_cfg" <<'PY'
        import re
        import sys

        def strip_comments(text):
            return "\n".join(line.split(";;", 1)[0] for line in text.splitlines())

        def parse_block(text, start_idx):
            depth = 0
            i = start_idx
            while i < len(text):
                if text[i] == "(":
                    depth += 1
                elif text[i] == ")":
                    depth -= 1
                    if depth == 0:
                        return text[start_idx:i + 1], i + 1
                i += 1
            raise ValueError("unbalanced parentheses")

        def extract_blocks(text, head):
            out = []
            idx = 0
            pat = re.compile(rf"\({re.escape(head)}\b")
            while True:
                m = pat.search(text, idx)
                if not m:
                    break
                block, idx = parse_block(text, m.start())
                out.append(block)
            return out

        def tokenize_flat(block):
            inner = block.strip()
            assert inner.startswith("(") and inner.endswith(")")
            return inner[1:-1].split()

        def check_kdb(label, path):
            with open(path, "r", encoding="utf-8") as f:
                text = strip_comments(f.read())

            errors = []
            defsrc_blocks = extract_blocks(text, "defsrc")
            if len(defsrc_blocks) != 1:
                errors.append(f"{label}: expected 1 defsrc block, found {len(defsrc_blocks)}")
                return errors

            defsrc = tokenize_flat(defsrc_blocks[0])[1:]
            idx_of = {k: i for i, k in enumerate(defsrc)}

            # Parse alias bodies so we can verify @nav is not a tap-hold.
            aliases = {}
            for ablock in extract_blocks(text, "defalias"):
                body = ablock.strip()[len("(defalias"):-1]
                pos = 0
                while pos < len(body):
                    while pos < len(body) and body[pos].isspace():
                        pos += 1
                    if pos >= len(body):
                        break
                    m = re.match(r"[^\s()]+", body[pos:])
                    if not m:
                        break
                    name = m.group(0)
                    pos += m.end()
                    while pos < len(body) and body[pos].isspace():
                        pos += 1
                    if pos >= len(body):
                        break
                    if body[pos] == "(":
                        val, pos = parse_block(body, pos)
                    else:
                        mv = re.match(r"[^\s()]+", body[pos:])
                        val = mv.group(0)
                        pos += mv.end()
                    aliases[name] = val

            layers = {}
            for lblock in extract_blocks(text, "deflayer"):
                toks = tokenize_flat(lblock)
                lname = toks[1]
                ltoks = toks[2:]
                if len(ltoks) != len(defsrc):
                    errors.append(
                        f"{label}: layer '{lname}' has {len(ltoks)} tokens, expected {len(defsrc)}"
                    )
                else:
                    layers[lname] = {defsrc[i]: ltoks[i] for i in range(len(defsrc))}

            # Deadlock invariants.
            if "deadlock" not in layers:
                errors.append(f"{label}: missing 'deadlock' layer")
            else:
                dl = layers["deadlock"]
                if dl.get("lalt") != "@nav":
                    errors.append(f"{label}: deadlock lalt={dl.get('lalt')} != @nav")
                nav_def = aliases.get("nav", "")
                if nav_def.startswith("(tap-hold"):
                    errors.append(f"{label}: @nav must not be tap-hold: {nav_def}")
                if dl.get("b") != "@dlshp":
                    errors.append(f"{label}: deadlock b={dl.get('b')} != @dlshp")
                if dl.get("5") != "5":
                    errors.append(f"{label}: deadlock 5={dl.get('5')} != 5")
                if "f5" in dl.values():
                    errors.append(f"{label}: deadlock shadows f5")

            # Gaming & deadlock shared invariants.
            for lname, sublayer in (("gaming", "@gg1"), ("deadlock", "@dl1")):
                if lname not in layers:
                    errors.append(f"{label}: missing '{lname}' layer")
                    continue
                lm = layers[lname]
                for mod in ("lalt", "ralt"):
                    if lm.get(mod) == "_":
                        errors.append(f"{label}: {lname} {mod} must not be '_'")
                for k in ("esc", "caps"):
                    if lm.get(k) != sublayer:
                        errors.append(f"{label}: {lname} {k}={lm.get(k)} != {sublayer}")

            # g1 invariant: g position is never ret.
            if "g1" not in layers:
                errors.append(f"{label}: missing 'g1' layer")
            elif layers["g1"].get("g") == "ret":
                errors.append(f"{label}: g1 g position must never be 'ret'")

            return errors

        all_errors = []
        all_errors.extend(check_kdb("ansi", sys.argv[1]))
        all_errors.extend(check_kdb("alice", sys.argv[2]))

        if all_errors:
            for e in all_errors:
                print(f"FAIL: {e}")
            sys.exit(1)
        print("kanata-properties OK (ansi, alice)")
        PY
        touch "$out"
      '';

    theme-properties =
      hydePkgs.runCommand "theme-properties-checked" {
        nativeBuildInputs = [hydePkgs.python3];
      } ''
        python3 - ${themeFiles} <<'PY'
        import json
        import os
        import re
        import sys
        import xml.etree.ElementTree as ET

        root = sys.argv[1]
        errors = []
        checked = {
            "userChrome": 0,
            "userContent": 0,
            "darkreader": 0,
            "widevine": 0,
            "noctalia": 0,
            "blender": 0,
        }

        placeholder_re = re.compile(r"@[A-Z0-9_]+@")

        for dirpath, _, filenames in os.walk(root):
            for fname in filenames:
                fpath = os.path.join(dirpath, fname)
                rel = os.path.relpath(fpath, root)

                if rel.endswith("/chrome/userChrome.css") or rel.endswith("/chrome/userContent.css"):
                    key = "userChrome" if fname == "userChrome.css" else "userContent"
                    checked[key] += 1
                    with open(fpath, "r", encoding="utf-8") as f:
                        hits = sorted(set(placeholder_re.findall(f.read())))
                    if hits:
                        errors.append(f"{rel}: unresolved placeholder(s): {hits}")
                elif rel.startswith("xdg/darkreader/") and rel.endswith(".json"):
                    checked["darkreader"] += 1
                    with open(fpath, "r", encoding="utf-8") as f:
                        json.load(f)
                elif rel == "xdg/net.imput.helium/WidevineCdm/latest-component-updated-widevine-cdm":
                    checked["widevine"] += 1
                    with open(fpath, "r", encoding="utf-8") as f:
                        json.load(f)
                elif rel == "xdg/noctalia/palettes/modus-vivendi-tinted.json":
                    checked["noctalia"] += 1
                    with open(fpath, "r", encoding="utf-8") as f:
                        json.load(f)
                elif rel.endswith("/scripts/presets/interface_theme/Modus_Vivendi_Tinted.xml"):
                    checked["blender"] += 1
                    tree = ET.parse(fpath)
                    xml_root = tree.getroot()
                    if xml_root.tag != "bpy":
                        errors.append(f"{rel}: root tag '{xml_root.tag}' != 'bpy'")
                    attr_count = sum(len(el.attrib) for el in xml_root.iter())
                    if attr_count < 300:
                        errors.append(f"{rel}: attribute count {attr_count} < 300")

        for k, count in checked.items():
            if count == 0:
                errors.append(f"no files matched category '{k}'")

        if errors:
            for e in errors:
                print(f"FAIL: {e}")
            sys.exit(1)
        print(f"theme-properties OK: {checked}")
        PY
        touch "$out"
      '';

    emacs-config =
      hydePkgs.runCommand "emacs-config-checked" {
        nativeBuildInputs = [hydePkgs.gnugrep hydePkgs.coreutils];
      } ''
        emacs_bin="${emacsPkg}/bin/emacs"
        # Extract the unwrapped emacs-pgtk-with-packages binary programmatically
        # when bin/emacs is a wrapper script (never hardcode store hashes).
        if head -c 2 "$emacs_bin" | grep -q '^#!'; then
          unwrapped="$(grep -oE '/nix/store/[^ "'"'"'`]+emacs[^ "'"'"'`]*' "$emacs_bin" | head -n 1 || true)"
          if [ -n "$unwrapped" ] && [ -x "$unwrapped" ]; then
            emacs_bin="$unwrapped"
          fi
        fi

        tmp_home="$(mktemp -d)"
        mkdir -p "$tmp_home/.config" "$tmp_home/.local/share" "$tmp_home/.local/state" "$tmp_home/.cache"
        ln -s ${emacsConfig} "$tmp_home/.config/emacs"

        set -o pipefail
        HOME="$tmp_home" \
        XDG_CONFIG_HOME="$tmp_home/.config" \
        XDG_DATA_HOME="$tmp_home/.local/share" \
        XDG_STATE_HOME="$tmp_home/.local/state" \
        XDG_CACHE_HOME="$tmp_home/.cache" \
          "$emacs_bin" --batch --script ${emacsCheckScript} -- \
            --repo ${emacsRepoSource} \
            --emacs-config ${emacsConfig} \
          2>&1 | tee check.out

        grep -q '^CHECK_OK$' check.out
        touch "$out"
      '';
  };
}
