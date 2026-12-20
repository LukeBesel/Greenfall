#!/usr/bin/env python3
"""[O053] Compares the heaps/wrecks signatures an --o053-mode=awayback run stored, over the cells
shown both before and after (the ring may shift by a cell when Lumi is set back)."""
import json, sys
d = json.load(open(sys.argv[1]))
bad = 0
for k in sorted(x for x in d if x.startswith("awayback_sig_")):
    a, b = d[k]
    for kind in ("heaps", "wrecks"):
        ca = {x[0] for x in a[kind]}
        cb = {x[0] for x in b[kind]}
        both = ca & cb
        A = sorted(json.dumps(x) for x in a[kind] if x[0] in both)
        B = sorted(json.dumps(x) for x in b[kind] if x[0] in both)
        diff = sorted(set(A) ^ set(B))
        bad += len(diff)
        print("%s %s: %d before, %d after, %d in cells shown both times, %d differ %s" % (k, kind, len(a[kind]), len(b[kind]), len(A), len(diff), diff[:4]))
print("PASS" if bad == 0 else "FAIL")
sys.exit(1 if bad else 0)
