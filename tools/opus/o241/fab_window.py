#!/usr/bin/env python3
"""[O241] When could a player buy Verdance's Bot Fabricator, and when would its first order pay?

Reads an autoplay report (tools/autoplay.gd writes screenshots/autoplay_report.json; the copy committed
at 6762a034 is a 95-minute Verdance run). hub_N_s = time the Nth main-path site woke, so hub_3_s is
Gantry Works (unlock), hub_6_s is Stack Works (Fuel piece -> drive reserve), drive_5_s the Mk V buy.

Thresholds (pinned 6762a034, see docs/opus/O241.md and O243.md):
  table              5,000 cubes / 200 Parts
  Juno builder_plans table + reserve + first Scoopie = 17,650 / 530 (only between plates and fuel)
  protected 1st order Scoopie + reserve            = 12,650 / 330

Run: git show 6762a034:screenshots/autoplay_report.json > /tmp/r.json
     python3 tools/opus/o241/fab_window.py /tmp/r.json
"""
import json
import sys

TH = {"table": (5000, 200), "juno_offer": (17650, 530), "protected_first_order": (12650, 330)}


def main(path):
    d = json.load(open(path))
    snaps = [e for e in d["log"] if "cubes" in e and "t" in e]
    marks = {k: d.get(k) for k in ("hub_3_s", "hub_4_s", "hub_5_s", "hub_6_s", "drive_5_s", "fabricator_s", "game_time_s")}
    print("marks (min):", {k: (round(v / 60.0, 1) if isinstance(v, (int, float)) else v) for k, v in marks.items()})
    lo = d.get("hub_3_s")
    hi = d.get("hub_6_s") or d.get("game_time_s")
    if lo is None:
        print("Gantry Works never woke in this run: the table was never offered.")
        return
    w = [s for s in snaps if lo <= s["t"] <= hi]
    print(f"Gantry -> Stack Works window: {len(w)} one-minute snapshots")
    print(f"  wallet max {max(s['cubes'] for s in w):,.0f} cubes, max {max(s['parts_cur'] for s in w):,.0f} Parts")
    for name, (c, p) in TH.items():
        both = sum(1 for s in w if s["cubes"] >= c and s["parts_cur"] >= p)
        cubes_only = sum(1 for s in w if s["cubes"] >= c)
        parts_only = sum(1 for s in w if s["parts_cur"] >= p)
        print(f"  {name:22s} {c:>6,} / {p:>3}: both {both:2d}, cubes alone {cubes_only:2d}, Parts alone {parts_only:2d} of {len(w)}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "screenshots/autoplay_report.json")
