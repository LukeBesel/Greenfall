#!/usr/bin/env python3
"""F016: turn the [f016] lines of a sweep log into the tables of docs/fable/F016.md.

    python3 tools/fable/f016/table.py LOG [--scenario NAME] [--horizon MIN]
"""
import json
import sys
from collections import defaultdict

COLS = ["id", "level", "cost", "gain", "payback", "dominated_by", "fair", "outside", "saved_s", "volume", "hexes"]


def load(path):
    steps = defaultdict(list)
    for line in open(path, errors="replace"):
        if line.startswith("[f016] {"):
            d = json.loads(line[7:])
            if d["tag"] == "step":
                d["offers"] = [dict(zip(COLS, o)) for o in d["offers"]]
                steps[d["scenario"]].append(d)
    return steps


def path_table(steps):
    print("| # | Bought | Price | Cubes/min before | Payback (min) | Offers | Dominated offers |")
    print("|---:|---|---:|---:|---:|---:|---|")
    for s in steps:
        pick = next((o for o in s["offers"] if o["id"] == s["pick"] and o["level"] == s["pick_level"]), None)
        dom = [f'{o["id"]} {o["level"]}' for o in s["offers"] if o["dominated_by"]]
        if pick:
            print(f'| {s["step"] + 1} | {pick["id"]} {pick["level"]} | {pick["cost"]:.0f} | {s["per_min"]:.1f} | '
                  f'{pick["payback"]:.1f} | {len(s["offers"])} | {", ".join(dom)} |')


def summary(steps, horizon):
    """Per upgrade: steps offered, steps dominated, best payback seen, first step picked."""
    seen = defaultdict(lambda: {"offered": 0, "dominated": 0, "nothing": 0, "best": None, "picked": [], "over": 0, "ratio": []})
    for s in steps:
        for o in s["offers"]:
            u = seen[o["id"]]
            u["offered"] += 1
            u["dominated"] += 1 if o["dominated_by"] else 0
            u["nothing"] += 1 if o["dominated_by"] == "not buying" else 0
            if o["payback"] >= 0:
                u["best"] = o["payback"] if u["best"] is None else min(u["best"], o["payback"])
                u["over"] += 1 if o["payback"] > horizon else 0
                if o["fair"] > 0:
                    u["ratio"].append(o["cost"] / o["fair"])
            else:
                u["over"] += 1
        if s["pick"]:
            seen[s["pick"]]["picked"].append(s["step"] + 1)
    print(f"| Upgrade | Offered | Dominated | Adds nothing | Payback over {horizon:.0f} min | Best payback (min) | Median price / fair price | Bought at steps |")
    print("|---|---:|---:|---:|---:|---:|---:|---|")
    for uid, u in sorted(seen.items(), key=lambda kv: (kv[1]["best"] is None, kv[1]["best"] or 0)):
        r = sorted(u["ratio"])
        med = f'{r[len(r) // 2]:.1f}x' if r else "n/a"
        best = f'{u["best"]:.1f}' if u["best"] is not None else "never"
        print(f'| {uid} | {u["offered"]} | {u["dominated"]} | {u["nothing"]} | {u["over"]} | {best} | {med} | '
              f'{", ".join(map(str, u["picked"])) or "never"} |')


def offers(step):
    print("| Offer | Price | +cubes/min | Payback (min) | Time saved (s) | New volume | New clean blocks | Dominated by | Fair price | Gate |")
    print("|---|---:|---:|---:|---:|---:|---:|---|---:|---|")
    for o in sorted(step["offers"], key=lambda o: o["payback"] if o["payback"] >= 0 else 1e9):
        pay = f'{o["payback"]:.1f}' if o["payback"] >= 0 else "never"
        print(f'| {o["id"]} {o["level"]} | {o["cost"]:.0f} | {o["gain"]:.2f} | {pay} | {o["saved_s"]:.0f} | {o["volume"]:.0f} | '
              f'{o["hexes"]} | {o["dominated_by"]} | {o["fair"]:.0f} | {o["outside"]} |')


def main():
    args = sys.argv[1:]
    log = args[0]
    only = args[args.index("--scenario") + 1] if "--scenario" in args else None
    horizon = float(args[args.index("--horizon") + 1]) if "--horizon" in args else 35.0
    at = int(args[args.index("--step") + 1]) if "--step" in args else None
    for name, steps in load(log).items():
        if only and name != only:
            continue
        print(f"\n### {name}\n")
        if at is not None:
            offers(steps[at - 1])
            continue
        path_table(steps)
        print()
        summary(steps, horizon)
        print(f'\nLast loadout: {steps[-1]["loadout"]} at {steps[-1]["per_min"]:.1f} cubes/min, {steps[-1]["spent"]:.0f} cubes spent.')


if __name__ == "__main__":
    main()
