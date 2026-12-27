#!/usr/bin/env python3
"""Executable invariant checks for GeoMacs (modules/programs/emacs).

Can be run both from `nix flake check .#emacs-config` (full check including
Emacs batch loading & ERT smoke tests) and standalone against mutated repo
copies (with `--static-only` or with `--emacs`).
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path


# Removed features/symbols that must not reappear in emacs/ or ui.el.
REMOVED_UI_FEATURES = {
    "novel",
    "binder",
    "citar",
    "org-roam",
    "prose",
    "wordnut",
    "org-remark",
    "org-transclusion",
    "org-noter",
    "biblio",
    "focus",
}

REMOVED_EMACS_TOKENS = [
    "geo-novel",
    "binder-",
    "org-roam",
    "citar-",
    "biblio-",
    "org-noter",
    "org-transclusion",
    "geo-writing-report",
    "geo-writing-history",
    "geo-hemingway",
    "palimpsest",
    "synosaurus",
    "wordnut",
    "org-remark",
    "SPC W",
]

REMOVED_README_TOKENS = [
    "novel.el",
    "org-roam",
    "Novel Studio",
    "geo-novel-organizer",
    "SPC W",
    "writing.el",
    "prose.el",
    "harper-ls",
]

LAZY_PACKAGES = [
    "dape",
    "org",
    "org-agenda",
    "org-capture",
    "elfeed",
    "dirvish",
    "magit",
    "eglot",
    "consult",
    "embark",
    "embrace",
    "expreg",
    "iedit",
    "wgrep",
    "olivetti",
    "org-modern",
    "org-appear",
    "org-fragtog",
    "cdlatex",
    "org-cliplink",
    "ace-window",
    "apheleia",
    "consult-flymake",
    "consult-imenu",
    "consult-register",
    "diff-hl",
    "diff-hl-show-hunk",
    "jinx",
    "vertico-repeat",
    "winner",
    "yasnippet",
]

# Face prefix inside `geo-quiet-faces` -> feature name required in after-init-hook.
FACE_PREFIX_TO_FEATURE = {
    "org-modern-": "org-modern",
    "org-agenda-": "org-agenda",
    "elfeed-": "elfeed",
    "dirvish-": "dirvish",
    "corfu-": "corfu",
    "marginalia-": "marginalia",
    "consult-": "consult",
    "which-key-": "which-key",
    "eldoc-box-": "eldoc-box",
    "iedit-": "iedit",
    "wgrep-": "wgrep",
    "flymake-": "flymake",
    "sideline-": "sideline",
    "eglot-": "eglot",
    "embrace-": "embrace",
    "markdown-": "markdown-mode",
    "olivetti-": "olivetti",
    "shr-": "shr",
    "nov-": "nov",
    "avy-": "avy",
    "ace-window-": "ace-window",
    "csv-": "csv-mode",
    "sly-": "sly",
    "web-mode-": "web-mode",
    "devdocs-": "devdocs",
}

EDITING_HELPER_SYMBOLS = [
    "geo-embrace-everywhere",
    "geo-embrace-add",
    "geo-embrace-delete",
    "geo-embrace-change",
    "geo-expreg-expand",
    "geo-expreg-contract",
    "geo-iedit-dwim",
    "geo-escape-normal",
]

EDITING_HELPER_COMMANDS = [
    "geo-embrace-add",
    "geo-embrace-delete",
    "geo-embrace-change",
    "geo-expreg-expand",
    "geo-expreg-contract",
    "geo-iedit-dwim",
    "geo-escape-normal",
]

CHECKER_SELF_FILES = {"check.nix", "check_emacs.py"}


# ---------------------------------------------------------------------------
# Minimal Emacs Lisp S-expression parser
# ---------------------------------------------------------------------------

@dataclass
class Sym:
    name: str

    def __repr__(self) -> str:
        return f"Sym({self.name!r})"


def tokenize_elisp(text: str):
    """Yield tokens from Emacs Lisp source, skipping comments and whitespace."""
    i = 0
    n = len(text)
    while i < n:
        c = text[i]
        if c in " \t\r\n\f":
            i += 1
            continue
        if c == ";":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if c == '"':
            j = i + 1
            buf = []
            while j < n and text[j] != '"':
                if text[j] == "\\" and j + 1 < n:
                    buf.append(text[j + 1])
                    j += 2
                else:
                    buf.append(text[j])
                    j += 1
            yield ("STR", "".join(buf))
            i = j + 1
            continue
        if c in "()":
            yield (c, c)
            i += 1
            continue
        if text.startswith("#'", i):
            yield ("FNQUOTE", "#'")
            i += 2
            continue
        if c == "'":
            yield ("QUOTE", "'")
            i += 1
            continue
        if c in "`@,":
            i += 1
            continue
        # Handle Elisp character literals like ?a or ?\s
        if c == "?" and i + 1 < n:
            if text[i + 1] == "\\" and i + 2 < n:
                j = i + 3
                while j < n and text[j] not in " \t\r\n\f()\";'`":
                    j += 1
                yield ("SYM", text[i:j])
                i = j
            else:
                yield ("SYM", text[i : i + 2])
                i += 2
            continue
        j = i
        while j < n and text[j] not in " \t\r\n\f()\";":
            j += 1
        yield ("SYM", text[i:j])
        i = j


def parse_elisp(text: str):
    """Parse Emacs Lisp source into nested Python lists, strings, and Sym."""
    tokens = list(tokenize_elisp(text))
    pos = 0

    def parse_one():
        nonlocal pos
        if pos >= len(tokens):
            raise ValueError("Unexpected EOF in elisp")
        kind, val = tokens[pos]
        pos += 1
        if kind == "(":
            items = []
            while pos < len(tokens) and tokens[pos][0] != ")":
                items.append(parse_one())
            if pos >= len(tokens):
                raise ValueError("Unclosed '(' in elisp")
            pos += 1
            return items
        if kind == ")":
            raise ValueError("Unexpected ')' in elisp")
        if kind in ("QUOTE", "FNQUOTE"):
            return [Sym("quote"), parse_one()]
        if kind == "STR":
            return val
        return Sym(val)

    forms = []
    while pos < len(tokens):
        try:
            forms.append(parse_one())
        except ValueError:
            break
    return forms


def unwrap_quote(expr):
    if isinstance(expr, list) and len(expr) == 2 and isinstance(expr[0], Sym) and expr[0].name == "quote":
        return expr[1]
    return expr


def parse_keys_el(keys_el_path: Path):
    """Extract menus, mode-specific-map, and meow-normal-state-keymap bindings."""
    forms = parse_elisp(keys_el_path.read_text(encoding="utf-8"))
    menus: dict[str, list[tuple[str, str, str]]] = {}
    keymaps: dict[str, list[tuple[str, str, str]]] = {}

    def record_binding(target: dict, name: str, raw_entry):
        entry = unwrap_quote(raw_entry)
        if isinstance(entry, list) and len(entry) >= 3:
            key = entry[0]
            label = entry[1]
            defn = unwrap_quote(entry[2])
            if isinstance(key, str) and isinstance(label, str) and isinstance(defn, Sym):
                target.setdefault(name, []).append((key, label, defn.name))

    for form in forms:
        if not isinstance(form, list) or not form or not isinstance(form[0], Sym):
            continue
        head = form[0].name
        if head == "geo-define-menu" and len(form) >= 2 and isinstance(form[1], Sym):
            name = form[1].name
            menus.setdefault(name, [])
            for raw_entry in form[2:]:
                record_binding(menus, name, raw_entry)
        elif head == "geo-define-keys" and len(form) >= 2 and isinstance(form[1], Sym):
            name = form[1].name
            keymaps.setdefault(name, [])
            for raw_entry in form[2:]:
                record_binding(keymaps, name, raw_entry)

    return menus, keymaps


def flatten_leader_bindings(menus: dict, keymaps: dict) -> dict[str, str]:
    """Flatten mode-specific-map + all reachable geo-*-map menus to { 'SPC ...': cmd }."""
    flat: dict[str, str] = {}

    def walk(prefix: str, entries: list[tuple[str, str, str]], seen: set[str]):
        for key, _label, defn in entries:
            full = f"{prefix} {key}"
            if defn in menus:
                if defn in seen:
                    continue
                walk(full, menus[defn], seen | {defn})
            else:
                flat[full] = defn

    walk("SPC", keymaps.get("mode-specific-map", []), set())
    return flat


def parse_org_cell(cell: str) -> str:
    """Strip Org verbatim/code markers (~...~, =...=) and trim whitespace."""
    s = cell.strip()
    if len(s) >= 2 and s[0] == s[-1] and s[0] in "~=":
        s = s[1:-1].strip()
    return s


def parse_keybindings_org(org_path: Path) -> dict[str, str]:
    """Parse all leader tables under '* Leader (SPC)' in org/keybindings.org."""
    lines = org_path.read_text(encoding="utf-8").splitlines()
    in_leader = False
    in_table = False
    is_leader_cmd_table = False
    bindings: dict[str, str] = {}

    for line in lines:
        if line.startswith("* "):
            if line.strip().startswith("* Leader"):
                in_leader = True
            elif in_leader:
                # Left the top-level Leader section
                break
            in_table = False
            is_leader_cmd_table = False
            continue

        if not in_leader:
            continue

        stripped = line.strip()
        if stripped.startswith("|"):
            cols = [c.strip() for c in stripped.strip("|").split("|")]
            if not in_table:
                in_table = True
                # Only compare 3-column Key | Action | Command tables
                headers = [h.lower() for h in cols]
                is_leader_cmd_table = (
                    len(headers) == 3
                    and headers[0] == "key"
                    and headers[2] == "command"
                )
                continue
            # Skip hline separators like |---+---|
            if re.fullmatch(r"[-+| ]+", stripped):
                continue
            if not is_leader_cmd_table or len(cols) < 3:
                continue
            raw_key = parse_org_cell(cols[0])
            raw_cmd = parse_org_cell(cols[2])
            if not raw_key.startswith("SPC "):
                continue
            if raw_cmd in ("/menu below/", "") or raw_cmd.startswith("/"):
                continue
            bindings[raw_key] = raw_cmd
        else:
            in_table = False
            is_leader_cmd_table = False

    return bindings


# ---------------------------------------------------------------------------
# Individual checks
# ---------------------------------------------------------------------------

def check_modular_layout(repo: Path) -> list[str]:
    errors = []
    emacs_dir = repo / "modules/programs/emacs"
    lisp_dir = emacs_dir / "lisp"
    if not lisp_dir.is_dir():
        return [f"layout: missing directory {lisp_dir}"]

    for el_file in sorted(lisp_dir.glob("*.el")):
        lines = el_file.read_text(encoding="utf-8").splitlines()
        if not lines or not lines[0].startswith(";;;"):
            errors.append(f"layout: {el_file.name} does not start with ';;;'")
        body_headers = [ln for ln in lines[1:] if ln.startswith(";;; ")]
        if not body_headers:
            errors.append(f"layout: {el_file.name} has no ';;; ' section headers")

    for org_file in sorted(emacs_dir.rglob("*.org")):
        text = org_file.read_text(encoding="utf-8")
        if re.search(r":tangle\s+[^\s]*lisp/", text):
            errors.append(f"layout: {org_file.relative_to(repo)} tangles into lisp/")

    return errors


def check_keybinding_parity(repo: Path) -> list[str]:
    errors = []
    keys_el = repo / "modules/programs/emacs/lisp/keys.el"
    org_file = repo / "modules/programs/emacs/org/keybindings.org"
    if not keys_el.is_file() or not org_file.is_file():
        return ["parity: missing keys.el or org/keybindings.org"]

    menus, keymaps = parse_keys_el(keys_el)
    el_bindings = flatten_leader_bindings(menus, keymaps)
    org_bindings = parse_keybindings_org(org_file)

    el_keys = set(el_bindings)
    org_keys = set(org_bindings)

    for k in sorted(el_keys - org_keys):
        errors.append(f"parity: missing in keybindings.org: {k} -> {el_bindings[k]}")
    for k in sorted(org_keys - el_keys):
        errors.append(f"parity: extra in keybindings.org: {k} -> {org_bindings[k]}")
    for k in sorted(el_keys & org_keys):
        if el_bindings[k] != org_bindings[k]:
            errors.append(
                f"parity: mismatch for {k}: keys.el has {el_bindings[k]}, keybindings.org has {org_bindings[k]}"
            )
    return errors


def check_meow_macros(repo: Path) -> list[str]:
    errors = []
    keys_el = repo / "modules/programs/emacs/lisp/keys.el"
    if not keys_el.is_file():
        return ["meow-macro: missing keys.el"]

    menus, keymaps = parse_keys_el(keys_el)
    normal_cmds = {defn for _k, _l, defn in keymaps.get("meow-normal-state-keymap", [])}
    for req in ("kmacro-start-macro-or-insert-counter", "kmacro-end-or-call-macro"):
        if req not in normal_cmds:
            errors.append(f"meow-macro: {req} must be bound in meow-normal-state-keymap")

    leader = flatten_leader_bindings(menus, keymaps)
    forbidden = {
        "kmacro-start-macro-or-insert-counter",
        "kmacro-end-or-call-macro",
        "meow-end-or-call-kmacro",
    }
    for k, cmd in sorted(leader.items()):
        if cmd in forbidden:
            errors.append(f"meow-macro: forbidden macro command {cmd} bound under leader at {k}")
    return errors


def check_deferred_face_theming(repo: Path) -> list[str]:
    errors = []
    ui_el = repo / "modules/programs/emacs/lisp/ui.el"
    if not ui_el.is_file():
        return ["ui-faces: missing lisp/ui.el"]

    forms = parse_elisp(ui_el.read_text(encoding="utf-8"))
    quiet_body = None
    after_load_features: set[str] = set()

    def scan_for_features(node):
        if not isinstance(node, list):
            return
        # Match (dolist (feature '(...)) (with-eval-after-load feature (geo-quiet-faces)))
        if (
            len(node) >= 3
            and isinstance(node[0], Sym)
            and node[0].name == "dolist"
            and isinstance(node[1], list)
            and len(node[1]) == 2
            and isinstance(node[1][0], Sym)
            and node[1][0].name == "feature"
        ):
            feat_list = unwrap_quote(node[1][1])
            if isinstance(feat_list, list) and all(isinstance(x, Sym) for x in feat_list):
                after_load_features.update(x.name for x in feat_list)
        for item in node:
            scan_for_features(item)

    for form in forms:
        if (
            isinstance(form, list)
            and len(form) >= 2
            and isinstance(form[0], Sym)
            and form[0].name == "defun"
            and isinstance(form[1], Sym)
            and form[1].name == "geo-quiet-faces"
        ):
            quiet_body = form
        if (
            isinstance(form, list)
            and len(form) >= 2
            and isinstance(form[0], Sym)
            and form[0].name == "add-hook"
            and unwrap_quote(form[1]) == Sym("after-init-hook")
        ):
            scan_for_features(form)

    if quiet_body is None:
        errors.append("ui-faces: geo-quiet-faces definition not found in lisp/ui.el")
    if not after_load_features:
        errors.append("ui-faces: after-init-hook with-eval-after-load feature list not found in lisp/ui.el")

    for dead in sorted(after_load_features & REMOVED_UI_FEATURES):
        errors.append(f"ui-faces: dead removed feature '{dead}' in after-init-hook with-eval-after-load list")

    if quiet_body is not None:
        text_symbols: set[str] = set()

        def collect_syms(node):
            if isinstance(node, Sym):
                text_symbols.add(node.name)
            elif isinstance(node, list):
                for item in node:
                    collect_syms(item)

        collect_syms(quiet_body)
        for prefix, feature in sorted(FACE_PREFIX_TO_FEATURE.items()):
            if any(s.startswith(prefix) for s in text_symbols):
                if feature not in after_load_features:
                    errors.append(
                        f"ui-faces: faces with prefix '{prefix}' styled in geo-quiet-faces "
                        f"but '{feature}' is missing from after-init-hook with-eval-after-load list"
                    )

    return errors


def check_stale_emacs_hints(repo: Path) -> list[str]:
    errors = []
    emacs_dir = repo / "modules/programs/emacs"
    for path in sorted(emacs_dir.rglob("*")):
        if not path.is_file():
            continue
        if path.name in CHECKER_SELF_FILES:
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        for token in REMOVED_EMACS_TOKENS:
            if token in text:
                rel = path.relative_to(repo)
                errors.append(f"stale-hint: '{token}' found in {rel}")
    return errors


def check_readme(repo: Path) -> list[str]:
    errors = []
    readme = repo / "README.org"
    if not readme.is_file():
        return ["readme: README.org not found"]

    text = readme.read_text(encoding="utf-8")
    for match in re.finditer(r"\[\[file:([^\]\[]+?)(?:::[^\]]*)?\]", text):
        target = match.group(1).strip()
        target_path = repo / target
        if not target_path.exists():
            errors.append(f"readme: broken [[file:{target}]] link")

    for token in REMOVED_README_TOKENS:
        if token in text:
            errors.append(f"readme: removed feature reference '{token}' found in README.org")
    return errors


def check_emacs_batch(repo: Path, emacs_bin: str, emacs_config: Path) -> list[str]:
    """Load init.el in batch Emacs, require lazy packages, check commands and ERT smoke tests."""
    errors = []
    keys_el = repo / "modules/programs/emacs/lisp/keys.el"
    menus, keymaps = parse_keys_el(keys_el)
    leader_cmds = sorted(set(flatten_leader_bindings(menus, keymaps).values()))
    normal_cmds = sorted(
        {
            defn
            for _k, _l, defn in keymaps.get("meow-normal-state-keymap", [])
            if defn not in menus
        }
    )
    all_cmds = sorted(set(leader_cmds + normal_cmds))

    lazy_list = " ".join(LAZY_PACKAGES)
    cmds_list = " ".join(all_cmds)
    helpers_list = " ".join(EDITING_HELPER_SYMBOLS)
    helper_cmds_list = " ".join(EDITING_HELPER_COMMANDS)

    elisp = f"""(progn
(require 'ert)
(setq debug-on-error t)
(let ((init (expand-file-name ".config/emacs/init.el" (getenv "HOME"))))
  (load init nil nil))
(dolist (pkg '({lazy_list}))
  (condition-case err
      (require pkg)
    (error
     (princ (format "ERROR: require %s failed: %s\\n" pkg (error-message-string err)))
     (kill-emacs 1))))
(let ((bad nil))
  (dolist (cmd '({cmds_list}))
    (unless (commandp cmd)
      (push cmd bad)))
  (when bad
    (princ (format "ERROR: non-commandp bound symbols: %s\\n" (mapconcat #'symbol-name (nreverse bad) ", ")))
    (kill-emacs 1)))
(ert-deftest geo-check-editing-helpers-defined ()
  (dolist (sym '({helpers_list}))
    (should (fboundp sym)))
  (dolist (cmd '({helper_cmds_list}))
    (should (commandp cmd))))
(ert-deftest geo-check-escape-normal-smoke ()
  (with-temp-buffer
    (insert "hello world")
    (goto-char (point-min))
    (should (fboundp 'geo-escape-normal))
    (geo-escape-normal)))
(let ((stats (ert-run-tests-batch)))
  (unless (zerop (ert-stats-completed-unexpected stats))
    (kill-emacs 1)))
(princ "BATCH_OK\\n"))"""

    with tempfile.TemporaryDirectory(prefix="geomacs-check-") as tmp:
        tmp_path = Path(tmp)
        home_dir = tmp_path / "home"
        cfg_dir = home_dir / ".config"
        cfg_dir.mkdir(parents=True)
        (cfg_dir / "emacs").symlink_to(emacs_config)
        (home_dir / ".local/share").mkdir(parents=True)
        (home_dir / ".local/state").mkdir(parents=True)
        (home_dir / ".cache").mkdir(parents=True)

        env = os.environ.copy()
        env["HOME"] = str(home_dir)
        env["XDG_CONFIG_HOME"] = str(cfg_dir)
        env["XDG_DATA_HOME"] = str(home_dir / ".local/share")
        env["XDG_STATE_HOME"] = str(home_dir / ".local/state")
        env["XDG_CACHE_HOME"] = str(home_dir / ".cache")

        proc = subprocess.run(
            [emacs_bin, "--batch", "--eval", elisp],
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )
        if proc.returncode != 0 or "BATCH_OK" not in proc.stdout:
            output = (proc.stdout + "\n" + proc.stderr).strip()
            errors.append(f"emacs-batch: failed (exit {proc.returncode}):\n{output}")

    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate GeoMacs invariants.")
    parser.add_argument("--repo", required=True, type=Path, help="Path to nixos repo root")
    parser.add_argument("--emacs", help="Path to unwrapped emacs binary")
    parser.add_argument("--emacs-config", type=Path, help="Path to built .config/emacs directory")
    parser.add_argument("--static-only", action="store_true", help="Skip Emacs batch check")
    args = parser.parse_args()

    repo = args.repo.resolve()
    checks = [
        ("modular-layout", lambda: check_modular_layout(repo)),
        ("keybinding-parity", lambda: check_keybinding_parity(repo)),
        ("meow-macros", lambda: check_meow_macros(repo)),
        ("deferred-face-theming", lambda: check_deferred_face_theming(repo)),
        ("stale-emacs-hints", lambda: check_stale_emacs_hints(repo)),
        ("readme", lambda: check_readme(repo)),
    ]

    if not args.static_only:
        if not args.emacs or not args.emacs_config:
            print("ERROR: --emacs and --emacs-config are required unless --static-only is set", file=sys.stderr)
            return 2
        checks.append(
            ("emacs-batch", lambda: check_emacs_batch(repo, args.emacs, args.emacs_config.resolve()))
        )

    all_errors: list[str] = []
    for name, fn in checks:
        errs = fn()
        if errs:
            print(f"[FAIL] {name} ({len(errs)} error(s))")
            for err in errs:
                print(f"  - {err}")
            all_errors.extend(errs)
        else:
            print(f"[PASS] {name}")

    if all_errors:
        print(f"\nemacs-config check failed with {len(all_errors)} error(s).", file=sys.stderr)
        return 1
    print("\nAll emacs-config checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
