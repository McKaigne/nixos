"""Property checks for Umbriel, Kanata, and theme derivations."""

import json
import os
import re
import sys
import tomllib
import xml.etree.ElementTree as ET


def check_umbriel(cfg_path, expected_bar_width_str, expected_opacity_str):
    expected_bar_width = int(float(expected_bar_width_str))
    expected_opacity = float(expected_opacity_str)
    with open(cfg_path, "rb") as f:
        data = tomllib.load(f)

    errors = []

    submaps = set()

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
    for key in data.get("keybind", []):
        if isinstance(key, dict):
            m = re.match(r"^submap\[([^]]+)\],", str(key.get("key", "")))
            if m:
                submaps.add(m.group(1))
    bad_submaps = sorted(s for s in submaps if s != "region")
    if bad_submaps:
        errors.append(f"unexpected submap(s): {bad_submaps} (only 'region' allowed)")

    appearance = data.get("appearance", {})
    for field in ("border_width", "outer_border_width"):
        if appearance.get(field) != 0:
            errors.append(f"appearance.{field}={appearance.get(field)} != 0")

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
            for u in matches:
                if u.get("opacity") != expected_opacity:
                    errors.append(f"{app_id} unfocused opacity={u.get('opacity')} != {expected_opacity}")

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
        width = qs.get("default_floating_size_px", {}).get("width")
        if width != expected_bar_width:
            errors.append(f"helium-quicksearch width={width} != barWidth={expected_bar_width}")

    return errors, f"umbriel-properties OK: {cfg_path}"


def _parse_block(text, start_idx):
    depth = 0
    for i in range(start_idx, len(text)):
        if text[i] == "(":
            depth += 1
        elif text[i] == ")":
            depth -= 1
            if depth == 0:
                return text[start_idx : i + 1], i + 1
    raise ValueError("unbalanced parentheses")


def _extract_blocks(text, head):
    out, idx = [], 0
    pat = re.compile(rf"\({re.escape(head)}\b")
    while (m := pat.search(text, idx)):
        block, idx = _parse_block(text, m.start())
        out.append(block)
    return out


def _check_kdb(label, path):
    with open(path, "r", encoding="utf-8") as f:
        text = "\n".join(line.split(";;", 1)[0] for line in f.read().splitlines())

    defsrc_blocks = _extract_blocks(text, "defsrc")
    if len(defsrc_blocks) != 1:
        return [f"{label}: expected 1 defsrc block, found {len(defsrc_blocks)}"]

    defsrc = defsrc_blocks[0].strip()[1:-1].split()[1:]
    aliases = {}
    for ablock in _extract_blocks(text, "defalias"):
        body = ablock.strip()[len("(defalias") : -1]
        pos = 0
        while pos < len(body):
            while pos < len(body) and body[pos].isspace():
                pos += 1
            if not (m := re.match(r"[^\s()]+", body[pos:])):
                break
            name = m.group(0)
            pos += m.end()
            while pos < len(body) and body[pos].isspace():
                pos += 1
            if pos >= len(body):
                break
            if body[pos] == "(":
                val, pos = _parse_block(body, pos)
            else:
                mv = re.match(r"[^\s()]+", body[pos:])
                val, pos = mv.group(0), pos + mv.end()
            aliases[name] = val

    errors, layers = [], {}
    for lblock in _extract_blocks(text, "deflayer"):
        toks = lblock.strip()[1:-1].split()
        lname, ltoks = toks[1], toks[2:]
        if len(ltoks) != len(defsrc):
            errors.append(f"{label}: layer '{lname}' has {len(ltoks)} tokens, expected {len(defsrc)}")
        else:
            layers[lname] = dict(zip(defsrc, ltoks))

    if "deadlock" not in layers:
        errors.append(f"{label}: missing 'deadlock' layer")
    else:
        dl = layers["deadlock"]
        if dl.get("lalt") != "@nav":
            errors.append(f"{label}: deadlock lalt={dl.get('lalt')} != @nav")
        if (nav_def := aliases.get("nav", "")).startswith("(tap-hold"):
            errors.append(f"{label}: @nav must not be tap-hold: {nav_def}")
        if dl.get("b") != "@dlshp":
            errors.append(f"{label}: deadlock b={dl.get('b')} != @dlshp")
        if dl.get("5") != "5":
            errors.append(f"{label}: deadlock 5={dl.get('5')} != 5")
        if "f5" in dl.values():
            errors.append(f"{label}: deadlock shadows f5")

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

    if "g1" not in layers:
        errors.append(f"{label}: missing 'g1' layer")
    elif layers["g1"].get("g") == "ret":
        errors.append(f"{label}: g1 g position must never be 'ret'")

    return errors


def check_kanata(ansi_path, alice_path):
    errors = _check_kdb("ansi", ansi_path) + _check_kdb("alice", alice_path)
    return errors, "kanata-properties OK (ansi, alice)"


def check_theme(root):
    placeholder_re = re.compile(r"@[A-Z0-9_]+@")
    section_re = re.compile(r"^\[[^\[\]\\]+\](?:\[[^\[\]\\]+\])*$")
    required_kde_keys = {
        "[General]": ("Name", "ColorScheme"),
        "[Colors:Window]": ("BackgroundNormal",),
        "[Colors:Header]": ("BackgroundNormal",),
        "[Colors:Header][Inactive]": ("BackgroundNormal",),
        "[Colors:Selection]": ("BackgroundNormal",),
    }
    checked = dict.fromkeys(
        ("userChrome", "userContent", "darkreader", "widevine", "noctalia", "blender", "kde_colors"), 0
    )
    errors = []

    for dirpath, _, filenames in os.walk(root):
        for fname in filenames:
            fpath = os.path.join(dirpath, fname)
            rel = os.path.relpath(fpath, root)
            if rel.endswith(("/chrome/userChrome.css", "/chrome/userContent.css")):
                checked["userChrome" if fname == "userChrome.css" else "userContent"] += 1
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
            elif rel == "xdg/kdeglobals" or (rel.startswith("xdg-data/") and rel.endswith(".colors")):
                checked["kde_colors"] += 1
                sections = {}
                current_section = None
                with open(fpath, "r", encoding="utf-8") as f:
                    for raw_line in f:
                        line = raw_line.strip()
                        if not line:
                            continue
                        if line.startswith("["):
                            if not section_re.match(line):
                                errors.append(f"{rel}: malformed INI section header: {line}")
                                current_section = None
                            else:
                                current_section = line
                                sections.setdefault(current_section, {})
                        elif current_section is not None and "=" in line:
                            key, val = line.split("=", 1)
                            sections[current_section][key.strip()] = val.strip()
                for sec, keys in required_kde_keys.items():
                    if sec not in sections:
                        errors.append(f"{rel}: missing required INI section {sec}")
                    else:
                        for key in keys:
                            if not sections[sec].get(key):
                                errors.append(f"{rel}: missing required key {key} in {sec}")
            elif rel.endswith("/scripts/presets/interface_theme/Modus_Vivendi_Tinted.xml"):
                checked["blender"] += 1
                xml_root = ET.parse(fpath).getroot()
                if xml_root.tag != "bpy":
                    errors.append(f"{rel}: root tag '{xml_root.tag}' != 'bpy'")
                attr_count = sum(len(el.attrib) for el in xml_root.iter())
                if attr_count < 300:
                    errors.append(f"{rel}: attribute count {attr_count} < 300")

    for k, count in checked.items():
        if count == 0:
            errors.append(f"no files matched category '{k}'")

    return errors, f"theme-properties OK: {checked}"


def main():
    commands = {
        "umbriel": (3, check_umbriel),
        "kanata": (2, check_kanata),
        "theme": (1, check_theme),
    }
    if len(sys.argv) < 2 or sys.argv[1] not in commands:
        sys.exit(f"Usage: {sys.argv[0]} {{{'|'.join(commands)}}} <args...>")
    nargs, fn = commands[sys.argv[1]]
    if len(sys.argv) - 2 != nargs:
        sys.exit(f"{sys.argv[1]} expects {nargs} argument(s)")
    errors, ok_msg = fn(*sys.argv[2:])
    if errors:
        for e in errors:
            print(f"FAIL: {e}")
        sys.exit(1)
    print(ok_msg)


if __name__ == "__main__":
    main()
