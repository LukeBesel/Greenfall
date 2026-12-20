#!/usr/bin/env python3
"""O027: summarise haul_stress.gd output lines ("[o027] {...}") as a Markdown table.
Usage: python3 table.py LOG [LOG...]"""
import json, sys, statistics as st
from collections import defaultdict

rows = defaultdict(list)
for path in sys.argv[1:]:
    for line in open(path):
        if not line.startswith("[o027] {"):
            continue
        r = json.loads(line[7:])
        rows[(r["planet"], r.get("hub_index"), r["keep"], r["C"], r["H"], r["haul_tier"], r["clean_tier"])].append(r)

def med(rs, k):
    return st.median([r[k] for r in rs])

print("| planet/hub | keep | C:H | tiers c/h | n | made/min | hauled/min | end waiting (stranded) | max backlog | wait med / p90 / max s | oldest left s | fill | haul idle | idle w/ work | cleaner idle | cons. err |")
print("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
for k in sorted(rows, key=lambda k: (k[0], k[1], -k[2], k[3], k[4])):
    rs = rows[k]
    p, h, keep, C, H, ht, ct = k
    print(f"| {p}/{h} | {keep:g} | {C}:{H} | {ct}/{ht} | {len(rs)} | {med(rs,'made_per_min'):.1f} | {med(rs,'bales_per_min'):.1f} | "
          f"{med(rs,'waiting_end'):.0f} ({max(r['stranded_end'] for r in rs)}) | {max(r['backlog_max'] for r in rs)} | "
          f"{med(rs,'wait_med_s'):.0f} / {med(rs,'wait_p90_s'):.0f} / {max(r['wait_max_s'] for r in rs):.0f} | {max(r['oldest_waiting_s'] for r in rs):.0f} | "
          f"{med(rs,'fill'):.2f} | {med(rs,'haul_idle_frac'):.2f} | {med(rs,'haul_idle_with_work_frac'):.2f} | {med(rs,'cleaner_idle_frac'):.2f} | "
          f"{max(abs(r['conservation_err']) for r in rs):.3g} |")
