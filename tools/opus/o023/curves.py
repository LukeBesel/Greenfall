#!/usr/bin/env python3
"""O023: compare departure curves on real counted land.

Input: worlds.json written by tools/opus/o023/world_counts.gd during a real
`--walk-planets --walk-planets-all` run (counted cells, full grid cells, hubs).
Game data is read from data/*.json in the checkout given by --repo.

Throughput per Scoopie comes from the F014 real-SphereCrew bench (22.5 / 37.5 /
60 hexes per hour at Mk I / II / III); Mk IV is scaled from Mk III by the tier
multipliers (estimate, not measured). The fleet at cap follows
BotFabricator.cap_for_cells(grid cells) with the default 3:1 Scoopie:Haul Bug mix.
At-cap minutes are a lower bound (no build-up, hauling never short).
"""
import argparse, json, math, os

ORDER = ["verdance", "ochre", "tidewell", "rime", "anvil"]
CURVES = {
    "A flat": [0.15, 0.15, 0.15, 0.15, 1.0],
    "B gentle": [0.15, 0.20, 0.30, 0.40, 1.0],
    "C steep": [0.15, 0.25, 0.40, 0.50, 1.0],
    "Codex local": [0.15, 0.25, 0.35, 0.45, 1.0],  # OPUS_REPLY 81878d3
}
# Tier the player most likely has while working each planet (assumption).
TIER = {"verdance": 1, "ochre": 1, "tidewell": 2, "rime": 2, "anvil": 3}
MEASURED_PER_H = [22.5, 37.5, 60.0]  # F014, cells per hour per Scoopie


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("worlds")
    ap.add_argument("--repo", default=".")
    a = ap.parse_args()
    w = json.load(open(a.worlds))
    fab = json.load(open(os.path.join(a.repo, "data/fabricator.json")))
    robots = json.load(open(os.path.join(a.repo, "data/robots.json")))
    tiers = [t["mult"] for t in robots["tiers"]]
    per_h = MEASURED_PER_H + [MEASURED_PER_H[2] * tiers[3] / tiers[2]]
    mix = fab["default_mix"]
    share = mix["scoopie"] / sum(mix.values())
    unlock = ORDER.index(fab.get("unlock_planet", "tidewell"))

    print("planet    counted  grid_cells  cap  cleaners  tier  cells/min_at_cap  fabricator_on_first_visit")
    rows = {}
    for i, p in enumerate(ORDER):
        d = w[p]
        cap = max(1, round(d["cells_total"] / 1000 * fab["cap_per_kcell"]))
        cleaners = cap * share
        rate = cleaners * per_h[TIER[p]] / 60
        has_fab = p == "verdance" or i >= unlock
        rows[p] = (d["counted"], cap, rate)
        print(f"{p:9} {d['counted']:7} {d['cells_total']:11} {cap:4} {cleaners:9.1f}  Mk{TIER[p]+1:<3} {rate:16.1f}  {'yes' if has_fab else 'NO (Bot Bay only)'}")

    for name, gates in CURVES.items():
        print(f"\n{name}: gates {', '.join(f'{g:.0%}' for g in gates)} (Anvil = ending at 100%)")
        print("planet    gate  cells_needed  per_cap_robot  at_cap_min  vs_previous")
        prev = None
        for p, g in zip(ORDER, gates):
            counted, cap, rate = rows[p]
            need = math.ceil(counted * g)
            mins = need / rate
            ratio = "" if prev is None else f"x{mins / prev:.2f}"
            print(f"{p:9} {g:4.0%} {need:13} {need / cap:14.1f} {mins:11.1f}  {ratio}")
            prev = mins


if __name__ == "__main__":
    main()
