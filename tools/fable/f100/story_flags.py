#!/usr/bin/env python3
"""[F100] Which story flags (GameState.flags keys) does each side know?

Reads flag names from the game's scripts in three trees: PR 143's base, PR 143's head and the
current branch (HEAD). A flag one side writes and the other never reads is a place where a
carried-over change can go quiet.

    python3 tools/fable/f100/story_flags.py [--json]
"""
import json, re, subprocess, sys

PAT = r'flags(\[|\.get\(|\.has\(|\.erase\()\s*"[A-Za-z0-9_.]+"'
NAME = re.compile(r'"([A-Za-z0-9_.]+)"')
TREES = {"pr143_base": "faccc5bc", "pr143_head": "602cfce8bb42fa33bb853d887ab47c278325246b", "here": "HEAD"}


def flags(rev):
    p = subprocess.run(["git", "grep", "-n", "-o", "-E", PAT, rev, "--", "*.gd"], capture_output=True, text=True).stdout
    out = {}
    for line in p.split("\n"):
        if not line:
            continue
        _, path, _, m = line.split(":", 3)
        if path.startswith(("addons/", "tests/", "tools/", "systems/fable/")):
            continue
        out.setdefault(NAME.search(m).group(1), set()).add(path)
    return out


def main():
    f = {k: flags(v) for k, v in TREES.items()}
    res = {
        "counts": {k: len(v) for k, v in f.items()},
        "added_by_pr143": {k: sorted(f["pr143_head"][k]) for k in f["pr143_head"] if k not in f["pr143_base"]},
        "removed_by_pr143": sorted(k for k in f["pr143_base"] if k not in f["pr143_head"]),
        "only_here": {k: sorted(f["here"][k]) for k in f["here"] if k not in f["pr143_head"]},
        "only_in_pr143": {k: sorted(f["pr143_head"][k]) for k in f["pr143_head"] if k not in f["here"]},
    }
    if "--json" in sys.argv:
        print(json.dumps(res))
        return 0
    print("[f100] flag names in scripts: %s" % res["counts"])
    for key in ("added_by_pr143", "removed_by_pr143", "only_here", "only_in_pr143"):
        print("[f100] %s: %s" % (key, res[key]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
