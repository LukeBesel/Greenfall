#!/usr/bin/env python3
"""O130: classify tools/opus/o130/matrix.gd rows: after each layout's Continue (and the flight
home when Continue lands on Ochre), is Verdance's paid Bay order kept with its payment, or gone
with both its cubes and its Parts returned? Anything else is a fault."""
import json, sys
from collections import Counter, defaultdict

rows = json.load(open(sys.argv[1]))
vers = rows[0]["versions"]
c, ex = Counter(), defaultdict(list)
for r in rows[1:]:
    f, s = r["case"]["first"], r["case"]["second"]
    nm, m, t, b = r["file"], r["main"], r["tmp"], r["bak"]
    lab = "%s main=%s tmp=%s bak=%s" % (nm, vers[nm][m]["tag"] if m >= 0 else "-", vers[nm][t]["tag"], vers[nm][b]["tag"] if b >= 0 else "-")
    if not f["ok"]:
        c[(nm, "no continue")] += 1
        continue
    st = f if f["planet"] == 0 else (s.get("other_after_flight") or {})
    if st.get("planet") != 0:
        c[(nm, "Verdance not reached")] += 1
        continue
    o = st.get("order") or {}
    cat = "order kept (left %s, paid %s)" % (o.get("left"), o.get("paid")) if o else "order gone: cubes %.0f, Parts %.1f" % (st["cubes"], st["parts"])
    c[(nm, cat)] += 1
    ex[(nm, cat)].append(lab)
for k, v in sorted(c.items()):
    print("%-12s %-60s %d" % (k[0], k[1], v))
    for e in ex[k][:3]:
        print("      ", e)
