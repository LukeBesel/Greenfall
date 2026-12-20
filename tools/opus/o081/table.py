#!/usr/bin/env python3
"""O081/O087: tabulate [o081] JSON lines from run.gd (stdin or files)."""
import json, sys
rows = []
src = [open(f) for f in sys.argv[1:]] or [sys.stdin]
for fh in src:
    for line in fh:
        if line.startswith("[o081] "):
            rows.append(json.loads(line[7:]))
hdr = "| mode | seed | haul m | gap m | dens | min | pieces | pieces/min | income/min | m foot | m ride | scoop s | press s | bale s | haul s | travel s | stops | s/stop | mounts | left vol | skip | lane miss |"
print(hdr)
print("|" + "---|" * (hdr.count("|") - 1))
for r in rows:
    o = r["opts"]
    print("| %s | %d | %g | %g | %g | %.1f | %d | %.1f | %.1f | %.0f | %.0f | %.0f | %.0f | %.0f | %.0f | %.0f | %d | %.2f | %d | %.1f | %d | %d |" % (
        r["mode"], r["seed"], o["haul_m"], o["gap_m"], o["density"], r["time_s"] / 60, r["pieces"], r["pieces_min"], r["income_min"],
        r["m_foot"], r["m_ride"], r["s_scoop"], r["s_press"], r["s_bale"], r["s_haul"], r["s_travel"], r["bale_stops"], r["bale_s_each"],
        r["mounts"], r["left_vol"], r["skipped"], r.get("lane_miss", -1)))
