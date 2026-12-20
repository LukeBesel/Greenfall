#!/usr/bin/env python3
"""[O175] Card downtime after the first hour from tools/opus/o175 traces.

usage: python3 downtime.py run1.json [run2.json ...]
For every card current at any time in [60, end] minutes: how long it stayed current (clipped
to the window), and the longest, median and count of waits over 12 and 15 minutes
(docs/BALANCE.md: never more than about 12 minutes without something new; no pure-grind wait
over about 15 minutes). Also robots, hexes and money at 60 and at the end."""
import json, sys, statistics as st

for path in sys.argv[1:]:
    d = json.load(open(path))
    cards = d["cards"]; tr = d["trace"]
    end = tr[-1]["t"] if tr else 0.0
    spans = []
    for i, c in enumerate(cards):
        t0 = c["t"]; t1 = cards[i + 1]["t"] if i + 1 < len(cards) else end
        a, b = max(t0, 60.0), min(t1, end)
        if b > a:
            spans.append((round(b - a, 2), round(t0, 2), round(t1, 2), c["id"], c["type"], c["text"], i + 1 == len(cards)))
    durs = [s[0] for s in spans]
    def at(m):
        r = min(tr, key=lambda r: abs(r["t"] - m)) if tr else {}
        return {k: r.get(k) for k in ("t", "robots", "built", "hexes", "cubes", "parts", "far", "hub_level", "card")}
    print("==", path, d["mode"], "end %.1f min" % end)
    print("   at 60:", at(60)); print("   at end:", at(end))
    print("   cards in window: %d, changes after 60: %d" % (len(spans), sum(1 for c in cards if c["t"] >= 60)))
    if durs:
        print("   longest %.1f min, median %.1f, over 12 min: %d, over 15 min: %d" % (max(durs), st.median(durs), sum(x > 12 for x in durs), sum(x > 15 for x in durs)))
    for s in sorted(spans, reverse=True)[:6]:
        print("     %5.1f min  [%6.2f-%6.2f%s]  %s (%s) %s" % (s[0], s[1], s[2], " open" if s[6] else "", s[3], s[4], s[5]))
