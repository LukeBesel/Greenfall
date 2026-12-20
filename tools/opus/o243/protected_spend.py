#!/usr/bin/env python3
"""[O243] Spending estimate for Verdance's Bot Fabricator with protected funds (pinned 6762a034).

Rules copied from robots/fabricator/bot_fabricator.gd and data/*.json (check them if these change):
  required(order) = robot price + reserve_for(world)   (protected on, the default after build())
  reserve_for = max(reserve 12,500 cubes / 300 Parts,
                    Depot L3 bill 9,000 / 350 while rocket_piece_plates and hub level 2,
                    Mk V drive 1,200,000 / 300 once rocket_piece_fuel is set and drive < 5)
  Scoopie 150 / 30, Haul Bug 400 / 40, default mix 2 Scoopies : 1 Haul Bug, build 120 s.
  rocket_piece_fuel comes from Stack Works (main-path order 6); Mk V needs 15% clean.

Input: per-minute wallet from an autoplay run (min, cubes, cubes/s, Parts, hub).
Output: per phase, how many minutes the protected line could pay, and for a player who stops
spending, how long until the wallet covers price + reserve.

Run: python3 tools/opus/o243/protected_spend.py tools/opus/o243/autoplay_wallet_6762a034.csv
"""
import csv
import sys

PRICE = {"scoopie": (150, 30), "haulbug": (400, 40)}
MIX = ["scoopie", "scoopie", "haulbug"]
BUILD_S = 120
RESERVES = {
    "normal": (12500, 300),
    "depot_l3": (12500, 350),  # max(12,500, 9,000) cubes, max(300, 350) Parts
    "drive": (1200000, 300),
}


def line_cost_per_min():
    c = sum(PRICE[t][0] for t in MIX)
    p = sum(PRICE[t][1] for t in MIX)
    mins = len(MIX) * BUILD_S / 60.0
    return c / mins, p / mins


def main(path):
    rows = [r for r in csv.DictReader(open(path))]
    cpm, ppm = line_cost_per_min()
    print(f"line at full speed spends {cpm:.0f} cubes/min and {ppm:.1f} Parts/min (mix 2:1, 120 s)")
    parts_rate = []
    for a, b in zip(rows, rows[1:]):
        parts_rate.append(max(0.0, float(b["parts"]) - float(a["parts"])) / max(1e-6, float(b["min"]) - float(a["min"])))
    for phase, (rc, rp) in RESERVES.items():
        need_c, need_p = rc + PRICE["scoopie"][0], rp + PRICE["scoopie"][1]
        could = [r for r in rows if float(r["cubes"]) >= need_c and float(r["parts"]) >= need_p]
        print(f"\nphase {phase}: first Scoopie needs {need_c:,} cubes and {need_p} Parts in the wallet")
        print(f"  autoplay minutes where the protected line could pay: {len(could)} of {len(rows)}")
        for m in (45, 55, 65, 75):
            r = min(rows, key=lambda x: abs(float(x["min"]) - m))
            rate = float(r["rate_per_s"]) * 60.0
            short = max(0.0, need_c - float(r["cubes"]))
            wait = short / rate if rate > 0 else float("inf")
            share = cpm / rate * 100.0 if rate > 0 else float("inf")
            print(f"  at {float(r['min']):5.1f} min: wallet {float(r['cubes']):>7,.0f}, income {rate:>6,.0f}/min ->"
                  f" saver waits {wait:7.1f} min; line then uses {share:4.1f}% of cube income")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "tools/opus/o243/autoplay_wallet_6762a034.csv")
