#!/usr/bin/env python3
"""[O208] Worst crew-tick frame per scenario across probe logs, grouped by a tag.

Usage: python3 -I tools/opus/o208/summary.py TAG=/tmp/o208/base_208.log TAG=/tmp/o208/base_209.log ...
"""
import re, sys, statistics as st

rows = {}
for a in sys.argv[1:]:
    tag, path = a.split("=", 1)
    for line in open(path, errors="replace"):
        m = re.match(r"\[o208\] (\S+)\s+P=(\d+) paint=\w+ \| crew tick us med (\d+) p99 (\d+) max (\d+).*?>8ms (\d+)", line)
        if m:
            rows.setdefault((m.group(1), tag), []).append((int(m.group(5)) / 1000.0, int(m.group(6)), int(m.group(2))))
print("| scenario | tag | n | worst frame ms median | range | frames >8 ms | patches P |")
print("|---|---|---|---|---|---|---|")
for k in sorted(rows):
    v = rows[k]
    mx = [x[0] for x in v]
    print("| %s | %s | %d | %.1f | %.1f-%.1f | %s | %s |" % (k[0], k[1], len(v), st.median(mx), min(mx), max(mx), [x[1] for x in v], [x[2] for x in v]))
