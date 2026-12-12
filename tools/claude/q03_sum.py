#!/usr/bin/env python3
"""Q03: sums up [q03] FAULT lines of probe logs per base / station / kind (python3 tools/claude/q03_sum.py LOG...)."""
import re
import sys
from collections import Counter, defaultdict

KINDS = [("no prompt", "no prompt in reach"), ("prompt through wall", "prompt offered through"), ("HUD prompt", "HUD prompt"), ("anchor hidden", "anchor hidden"),
         ("eye in prop", r"camera eye inside .*\(PROP\)"), ("eye in wall", r"camera eye inside .*\(WORLD\)"),
         ("wall hides Lumi", "WORLD .* between the camera and Lumi"), ("prop hides Lumi", "PROP .* between the camera and Lumi")]
seen = set()
per = defaultdict(Counter)
blockers = defaultdict(Counter)
samples = Counter()
for path in sys.argv[1:]:
    for ln in open(path, errors="replace"):
        m = re.match(r"\[q03\] (\S+ hub \d+ .*?) \| (\S+) \('.*?\): (\d+) samples", ln)
        if m:
            samples[(m.group(1), m.group(2))] += int(m.group(3))
            continue
        if not ln.startswith("[q03] FAULT ") or ln in seen:
            continue
        seen.add(ln)
        base, st, rest = ln[12:].split(" | ", 2)
        for k, rx in KINDS:
            for part in rest.split("; "):
                if re.search(rx, part):
                    per[(base, st)][k] += 1
                    b = re.search(r"(?:by|inside|through|post|PROP|WORLD) (\S*/)?([^/\s]+/[^/\s]+) ", part)
                    if b:
                        blockers[(base, st, k)][b.group(2)] += 1
for key in sorted(set(per) | set(samples)):
    c = per.get(key, Counter())
    print("%-34s %-22s samples %3d  %s" % (key[0][:34], key[1][:22], samples.get(key, 0), ", ".join("%s %d" % kv for kv in c.items()) or "clean"))
    for k in c:
        print("    %-16s %s" % (k, ", ".join("%s x%d" % kv for kv in blockers[(key[0], key[1], k)].most_common(4))))
