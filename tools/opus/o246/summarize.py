"""O246-O250: mean per fleet size of the [o246] JSON lines in the given logs (python3 -I summarize.py LOG...)."""
import json, sys, statistics as st
rows = {}
for p in sys.argv[1:]:
    for line in open(p, errors="replace"):
        if line.startswith("[o246] "):
            o = json.loads(line[7:])
            rows.setdefault(o["size"], []).append(o)
keys = ["all_per_min", "per_min", "last15_per_min", "net", "bales_mean", "bales_max", "bales_end", "forks_end", "bales_made", "bales_hauled",
        "idle_per_cell", "idle_per_bale", "cells_min", "cells_med", "cells_max", "gini", "haul_gini", "wall_per_min"]
print("| size | runs | " + " | ".join(keys) + " | by_base (mean) |")
print("|" + "---|" * (len(keys) + 3))
for size in sorted(rows):
    rs = rows[size]
    vals = [st.mean(r[k] for r in rs) for k in keys]
    bb = [round(st.mean(r["by_base"][i] for r in rs)) for i in range(len(rs[0]["by_base"]))]
    print("| %d | %d | " % (size, len(rs)) + " | ".join("%.2f" % v for v in vals) + " | %s |" % bb)
for size in sorted(rows):
    print("curve", size, rows[size][0]["curve"], "per robot/min %.3f" % (st.mean(r["per_min"] for r in rows[size]) / (size / 2)))
