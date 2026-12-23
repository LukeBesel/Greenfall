#!/usr/bin/env python3
"""Reads a --fun-log log: every stretch in which nothing surprised the player, and what was asked then.

    tools/fun_gaps.py LOG [shortest gap in minutes, default 4]

"Surprise" leaves out what the player causes on a schedule: hexes, robots, upgrades, parts, card steps.
"""
import re
import sys

ROUTINE = ("part", "robot", "upgrade", "step", "milestone", "codex", "research", "toast:reward", "toast:info", "event_end")
rows = []
for ln in open(sys.argv[1], errors="replace"):
    m = re.match(r"\[fun\] ([\d.]+) (\S+) \| (.*)", ln)
    if m:
        rows.append((float(m[1]), m[2], m[3]))
if not rows:
    sys.exit("no [fun] lines: start the game with --fun-log")
least = float(sys.argv[2]) if len(sys.argv) > 2 else 4.0
last, step = rows[0][0], ""
for t, kind, text in rows + [(rows[-1][0], "end", "")]:
    if kind == "step":
        step = text
    built = kind == "toast:story" and re.search(r"built|Mk |online", text)
    if kind not in ROUTINE and not built:
        if t - last >= least:
            print("%6.1f to %6.1f  %5.1f min  on %s" % (last, t, t - last, step))
        last = t
kinds = {}
for _, kind, _ in rows:
    kinds[kind] = kinds.get(kind, 0) + 1
print("minutes %.1f to %.1f: %s" % (rows[0][0], rows[-1][0], ", ".join("%s %d" % kv for kv in sorted(kinds.items()))))
