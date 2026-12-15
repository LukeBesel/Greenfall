#!/usr/bin/env python3
"""F166: what the running game really asks the disk for, checked against the exported pack.

Input is a system-call trace of the real game booting into Verdance (see run_trace.gd) and the
log of a native `godot --export-pack`. Every path the game asked for inside the project is put in
one of these groups:

  alias      not found with this spelling, but found when case is ignored. Works in the editor on
             a Mac or Windows disk, fails on Linux and in every exported pack.
  unpacked   found on disk, used by the running game, and not stored in the pack.
  absent     not found under any spelling (optional files, engine probes excluded).

  python3 tools/fable/f166/runtime.py TRACE EXPORT_LOG [--root DIR] [--json OUT]
"""
import argparse
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import trace as tr  # noqa: E402

CALL = re.compile(r'^\d+\s+(\w+)\((?:AT_FDCWD, )?"([^"]+)"[^)]*\)?.*?= (-?\d+)(?: (E\w+))?')
PROBE = (".import", ".remap", ".uid", ".translation", ".md5", ".cache", ".godot-ignore", ".gdignore")


def read(trace_path, root):
    """path inside the project -> True when any call found it, False when every call failed."""
    root = str(Path(root).resolve()) + "/"
    seen = {}
    for line in open(trace_path, errors="replace"):
        m = CALL.match(line)
        if not m:
            continue
        path = m.group(2)
        if not path.startswith(root):
            continue
        rel = path[len(root):].rstrip("/")
        if not rel or rel.startswith((".godot/", ".git")):
            continue
        ok = int(m.group(3)) >= 0
        seen[rel] = seen.get(rel, False) or ok
    return seen


def classify(seen, t):
    out = defaultdict(list)
    for rel, ok in sorted(seen.items()):
        if ok:
            if rel in t.exact and not rel.endswith(PROBE) and rel != "project.godot" and t.in_pack(rel) is False:
                out["excluded" if t.excluded(rel) else "unpacked"].append(rel)
            continue
        if rel.endswith(PROBE):
            continue
        low = rel.lower()
        if low in t.lower:
            out["alias"].append((rel, t.lower[low][0]))
        elif low in t.dirs_lower:
            out["alias"].append((rel + "/", sorted(t.dirs_lower[low])[0] + "/"))
        else:
            out["absent"].append(rel)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("trace")
    ap.add_argument("export_log")
    ap.add_argument("--root", default=str(Path(__file__).resolve().parents[3]))
    ap.add_argument("--json")
    args = ap.parse_args()
    t = tr.Trace(args.root, "Linux", args.export_log)
    seen = read(args.trace, args.root)
    groups = classify(seen, t)
    found = sum(seen.values())
    print(f"{len(seen)} project paths asked for, {found} found, {len(seen) - found} not; pack holds {len(t.stored)} entries")
    for k in ("alias", "unpacked", "excluded", "absent"):
        print(f"\n{k}: {len(groups[k])}")
        for row in groups[k][:60]:
            print("  " + (f"{row[0]}  (the file is {row[1]})" if isinstance(row, tuple) else row))
    if args.json:
        Path(args.json).write_text(json.dumps(groups, indent=1))


if __name__ == "__main__":
    main()
