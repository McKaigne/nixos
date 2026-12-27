# Shared atomic convergence helpers for home.activation.* entries.
# Ignored by import-tree (leading _).
{
  pkgs,
  lib,
}: let
  mkConverge = {
    path,
    mode,
    label,
    lockFile ? null,
    writeTemp,
  }: let
    target = lib.escapeShellArg path;
    lockGuard =
      if lockFile == null
      then ""
      else let
        lock = lib.escapeShellArg lockFile;
      in ''
        if [ -e ${lock} ] || [ -L ${lock} ]; then
          echo "Warning: skipping ${label} (lock file exists: ${lockFile})" >&2
        else
      '';
    lockEnd =
      if lockFile == null
      then ""
      else ''
        fi
      '';
  in ''
    target=${target}
    targetDir="$(${pkgs.coreutils}/bin/dirname "$target")"

    if [ -n "''${DRY_RUN_CMD:-}" ]; then
      echo "Would converge ${label}"
    else
      ${lockGuard}
      ${pkgs.coreutils}/bin/mkdir -p "$targetDir"
      temporary="$(${pkgs.coreutils}/bin/mktemp "$targetDir/.converge.XXXXXX")"
      trap '${pkgs.coreutils}/bin/rm -f "$temporary"' EXIT
      ${writeTemp}
      ${pkgs.coreutils}/bin/chmod ${mode} "$temporary"
      if [ -f "$target" ] && ${pkgs.diffutils}/bin/cmp -s "$target" "$temporary"; then
        ${pkgs.coreutils}/bin/rm -f "$temporary"
      else
        ${pkgs.coreutils}/bin/mv "$temporary" "$target"
      fi
      trap - EXIT
      ${lockEnd}
    fi
  '';
in {
  json = {
    path,
    jqFilter,
    lockFile ? null,
    mode ? "600",
    label ? path,
  }:
    mkConverge {
      inherit path mode label lockFile;
      writeTemp = ''
        if [ -f "$target" ] && ${pkgs.jq}/bin/jq -e . "$target" >/dev/null 2>&1; then
          ${pkgs.jq}/bin/jq ${lib.escapeShellArg jqFilter} "$target" > "$temporary"
        else
          printf '{}' | ${pkgs.jq}/bin/jq ${lib.escapeShellArg jqFilter} > "$temporary"
        fi
      '';
    };

  ini = {
    path,
    sections,
    mode ? "644",
    label ? path,
  }: let
    sectionsJson = builtins.toJSON sections;
    script = pkgs.writeText "converge-ini.py" ''
      import json
      import os
      import re
      import sys

      target, out_path, spec_json = sys.argv[1], sys.argv[2], sys.argv[3]
      spec = json.loads(spec_json)

      lines = []
      if os.path.isfile(target):
          with open(target, "r", encoding="utf-8") as fh:
              lines = fh.read().splitlines(keepends=True)

      def format_val(v):
          if isinstance(v, bool):
              return "true" if v else "false"
          return str(v)

      section_re = re.compile(r"^\s*\[([^\]]+)\]\s*(?:[#;].*)?$")
      kv_re = re.compile(r"^(\s*[^=:#;\s][^=:]*?)(\s*=\s*)(.*)$")

      seen_sections = set()
      pending_keys = {}
      current_section = None
      out = []

      def flush_pending():
          if current_section and pending_keys:
              # Insert missing keys before trailing blank lines in this section.
              insert_at = len(out)
              while insert_at > 0 and out[insert_at - 1].strip() == "":
                  insert_at -= 1
              additions = [f"{k}={format_val(v)}\n" for k, v in pending_keys.items()]
              out[insert_at:insert_at] = additions
              pending_keys.clear()

      for line in lines:
          m = section_re.match(line)
          if m:
              flush_pending()
              name = m.group(1).strip()
              current_section = name if name in spec else None
              if current_section:
                  seen_sections.add(current_section)
                  pending_keys = dict(spec[current_section])
              out.append(line)
              continue
          if current_section:
              km = kv_re.match(line)
              if km:
                  key = km.group(1).strip()
                  if key in pending_keys:
                      ending = "\n" if line.endswith("\n") else ""
                      out.append(f"{km.group(1)}{km.group(2)}{format_val(pending_keys.pop(key))}{ending}")
                      continue
          out.append(line)

      flush_pending()

      for name, kv in spec.items():
          if name not in seen_sections:
              if out and not out[-1].endswith("\n"):
                  out[-1] += "\n"
              if out and out[-1].strip() != "":
                  out.append("\n")
              out.append(f"[{name}]\n")
              for k, v in kv.items():
                  out.append(f"{k}={format_val(v)}\n")

      with open(out_path, "w", encoding="utf-8") as fh:
          fh.writelines(out)
    '';
  in
    mkConverge {
      inherit path mode label;
      writeTemp = ''
        ${pkgs.python3}/bin/python3 ${script} "$target" "$temporary" ${lib.escapeShellArg sectionsJson}
      '';
    };

  keyVal = {
    path,
    pairs,
    separator ? " = ",
    mode ? "644",
    label ? path,
  }: let
    pairsJson = builtins.toJSON pairs;
    script = pkgs.writeText "converge-keyval.py" ''
      import json
      import os
      import sys

      target, out_path, sep, pairs_json = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
      pairs = json.loads(pairs_json)

      lines = []
      if os.path.isfile(target):
          with open(target, "r", encoding="utf-8") as fh:
              lines = fh.read().splitlines(keepends=True)

      def format_val(v):
          if isinstance(v, bool):
              return "true" if v else "false"
          return str(v)

      pending = dict(pairs)
      out = []
      for line in lines:
          stripped = line.lstrip()
          if stripped.startswith("#") or stripped.startswith(";") or not stripped.strip():
              out.append(line)
              continue
          matched = None
          for k in list(pending.keys()):
              if stripped.startswith(k):
                  rest = stripped[len(k):]
                  if rest.startswith(sep) or rest.lstrip().startswith(sep.strip()):
                      matched = k
                      break
          if matched is not None:
              ending = "\n" if line.endswith("\n") else ""
              out.append(f"{matched}{sep}{format_val(pending.pop(matched))}{ending}")
          else:
              out.append(line)

      if pending:
          if out and not out[-1].endswith("\n"):
              out[-1] += "\n"
          for k, v in pending.items():
              out.append(f"{k}{sep}{format_val(v)}\n")

      with open(out_path, "w", encoding="utf-8") as fh:
          fh.writelines(out)
    '';
  in
    mkConverge {
      inherit path mode label;
      writeTemp = ''
        ${pkgs.python3}/bin/python3 ${script} "$target" "$temporary" ${lib.escapeShellArg separator} ${lib.escapeShellArg pairsJson}
      '';
    };
}
