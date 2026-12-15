#!/usr/bin/env python3
"""F160: an active Verdance economy to the 15% gate with four delays combined.

    python3 tools/fable/f160/combined.py              the report tables (200 seeds)
    python3 tools/fable/f160/combined.py --seeds 50   fewer seeds
    python3 tools/fable/f160/combined.py --json       one JSON object
    python3 tools/fable/f160/combined.py --check      exit 1 unless the findings hold

Built on tools/verdance_pace.py, used as a library and not changed. Each run is
its "direct" route (or another of its player presets) with per-bite part drops
on a seed, plus any of:

build    Manual Bot Bay orders as SphereFleet runs them: one order per Bay,
         ASSEMBLY 60 s, and the robot joins only when Lumi comes back to the
         Bay to release it. The pace model adds a bought robot at once.
scarce   The pace model's own "low salvage" preset (parts 0.65).
scanner  Buried parts (data/parts.json chance_per_hex and rarities). While a
         purchase is short of Parts alone, Lumi leaves the junk and digs:
         DIG_S each, no scooping, a rarity rolled per dig (F015 used the mean).
local    Local-first dispatch: cleaners take the nearest dirty ground, so the
         cleaned disk grows outward and a hauler's trip with it. Sales are
         capped by what one Haul Bug moves at that distance (F014, measured on
         the real SphereCrew: 6.8 bales a minute at 26 m, 4.5 at about 98 m,
         3.0 at 147 m; a Scoopie presses 2.0 a minute).

Seeds are shared between variants, so every comparison is paired.
"""
import argparse
import json
import sys
from dataclasses import replace
from math import ceil, pi, sqrt
from pathlib import Path
from random import Random
from statistics import median

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import verdance_pace as vp  # noqa: E402

TARGET = (210.0, 300.0)  # 3.5 to 5 hours, in minutes
ASSEMBLY_MIN = 1.0  # SphereFleet.ASSEMBLY_SECONDS: "Building for 1 min."
LATE_MAX_S = 90.0  # Lumi finishes the load in hand before walking back
MISSED = 0.15  # share of orders whose "ready" toast is missed ...
MISSED_MIN = (3.0, 8.0)  # ... and released that many minutes later
DIG_S = 20.0  # F015: walk to the signal and dig (detector dig_time 1.3 s)
FIND = 0.8
PARTS = vp.data("parts")
RARITY_PARTS = [r["parts"] for r in PARTS["rarities"]]
RARITY_WEIGHTS = [r["weight"] for r in PARTS["rarities"]]
HEX_M2 = 0.866 * 17.0 ** 2  # a 17 m hex
PRESS_PER_MIN = 2.0
FACTORS = ("build", "scarce", "scanner", "local")
PLAYERS = {
    "direct": {},
    "focused": {"aim": 8, "boost": 0.8, "explore": 5, "active": 0.8},
    "exploring": {"aim": 16, "boost": 0.2, "explore": 10, "active": 0.52, "extras": True},
    "three per yard": {"crew": 3},
    "one arm": {"fabricator": vp.FAB["unlock_site"]},
}


def haul_limit(metres):
    """Bales a minute one Mk I Haul Bug sells from that far out (F014)."""
    return min(6.8, 441.0 / max(metres, 1.0))


class Combined(vp.Run):
    def __init__(self, route, seed, on):
        if "scarce" in on:
            route = replace(route, parts=route.parts * 0.65)
        super().__init__(route, drop_seed=None if "nodrops" in on else seed)
        self.on = set(on)
        self.rng = Random(seed * 7919 + 17)
        self.base_route = route
        self.pending = []  # [ready minute, yard, robot]
        self.build_wait = 0.0  # robot-minutes between paying and joining
        self.bay_blocked = 0.0  # minutes Lumi waited for a busy Bay
        self.stock = 0.0
        self.digs = 0
        self.dig_min = 0.0
        self.dug_parts = 0
        self.haul_lost = 0.0  # cubes not sold because the hauler was the limit
        self.waits = {}  # purchase -> minutes waited

    # local-first dispatch -------------------------------------------------
    def _sales(self):
        weight = total = 0.0
        for i, team in enumerate(self.fleet):
            if not team["scoopie"] or not team["haulbug"]:
                continue
            reach = sqrt(max(self.clean[i], 1.0) * HEX_M2 / pi)
            share = min(1.0, team["haulbug"] * haul_limit(reach) / (PRESS_PER_MIN * team["scoopie"]))
            weight += team["scoopie"] * min(self.base_route.sales, share)
            total += team["scoopie"]
        return weight / total if total else self.base_route.sales

    def advance_work(self, dt, work, moving):
        here, before, sold = self.here, self.clean[self.here], self.sold
        if "local" in self.on:
            self.r = replace(self.base_route, sales=self._sales())
        super().advance_work(dt, work, moving)
        if "local" in self.on and self.r.sales > 0:
            self.haul_lost += (self.sold - sold) * (self.base_route.sales / self.r.sales - 1)
        self.r = self.base_route
        if here == self.here:
            self.stock += max(0.0, self.clean[here] - before) * PARTS["chance_per_hex"] * FIND
        for order in [o for o in self.pending if o[0] <= self.time]:
            self.pending.remove(order)
            self.fleet[order[1]][order[2]] += 1
            # The walk back to the Bay: crews work, Lumi does not.
            super().advance_work(self.walk(self.base_route.travel / 2) / 60, False, False)

    # manual build waits ---------------------------------------------------
    def robot(self, robot):
        if "build" not in self.on:
            return super().robot(robot)
        yard = self.here
        while any(o[1] == yard for o in self.pending):
            self.bay_blocked += vp.MINUTES
            self.advance()
        super().robot(robot)
        self.fleet[yard][robot] -= 1
        late = self.rng.uniform(0, LATE_MAX_S) / 60
        if self.rng.random() < MISSED:
            late = self.rng.uniform(*MISSED_MIN)
        self.pending.append([self.time + ASSEMBLY_MIN + late, yard, robot])
        self.build_wait += ASSEMBLY_MIN + late

    def count(self, robot):
        return super().count(robot) + sum(1 for o in self.pending if o[2] == robot)

    def station(self, i):
        # A paid robot is not left in the Bay: Lumi releases it before flying on.
        while self.pending:
            self.advance()
        super().station(i)

    # scanner detours ------------------------------------------------------
    def buy(self, name, cost, *, wake=None, keep=None, story_bench=False):
        start = self.time
        need_cubes = cost.get("cubes", 0) + (keep or {}).get("cubes", 0)
        need_parts = cost.get("parts", 0) + (keep or {}).get("parts", 0)
        if "scanner" in self.on:
            while self.money >= need_cubes and self.parts < need_parts and self.stock >= 1.0:
                self.stock -= 1.0
                self.advance(DIG_S / 60.0, False)
                found = self.rng.choices(RARITY_PARTS, RARITY_WEIGHTS)[0]
                self.credit(0, found)
                self.digs += 1
                self.dug_parts += found
                self.dig_min += DIG_S / 60.0
        super().buy(name, cost, wake=wake, keep=keep, story_bench=story_bench)
        self.waits[name] = self.waits.get(name, 0.0) + self.time - start - 0.5


def play(player, seed, on):
    try:
        run = Combined(replace(vp.Route(), name=player, **PLAYERS[player]), seed, on).play()
    except RuntimeError:
        return None
    worst = max(run.waits, key=run.waits.get)
    return {"gate": run.times["gate"], "depart": run.times["Orbital drive"], "first_haul": run.times.get("haulbug 1", 0.0),
            "parts_wait": run.parts_wait, "cash_wait": run.cash_wait, "build_wait": run.build_wait, "bay_blocked": run.bay_blocked,
            "dig_min": run.dig_min, "digs": run.digs, "dug_parts": run.dug_parts, "haul_lost": run.haul_lost,
            "worst_buy": worst, "worst_buy_min": run.waits[worst], "longest_gap": run.longest[0], "longest_gap_at": run.longest[1],
            "end_parts": run.parts, "end_cubes": run.money}


def pct(values, p):
    s = sorted(values)
    return s[min(len(s) - 1, ceil(len(s) * p / 100) - 1)]


def summary(runs):
    done = [r for r in runs if r]
    gates = [r["gate"] for r in done]
    out = {"runs": len(runs), "stalled": len(runs) - len(done)}
    if not done:
        return out
    out.update({"p10": pct(gates, 10), "median": median(gates), "p90": pct(gates, 90), "p99": pct(gates, 99), "max": max(gates),
                "min": min(gates), "under": sum(g < TARGET[0] for g in gates) / len(gates),
                "inside": sum(TARGET[0] <= g <= TARGET[1] for g in gates) / len(gates), "over": sum(g > TARGET[1] for g in gates) / len(gates),
                "depart_median": median(r["depart"] for r in done)})
    for key in ("parts_wait", "cash_wait", "build_wait", "bay_blocked", "dig_min", "longest_gap", "haul_lost", "end_parts"):
        out[key] = median(r[key] for r in done)
    names = [r["worst_buy"] for r in done]
    out["worst_buy"] = max(set(names), key=names.count)
    out["worst_buy_share"] = names.count(out["worst_buy"]) / len(names)
    out["worst_buy_min"] = median(r["worst_buy_min"] for r in done if r["worst_buy"] == out["worst_buy"])
    return out


def measure(seeds):
    variants = {"none": ()}
    for f in FACTORS:
        variants["only " + f] = (f,)
    variants["all four"] = FACTORS
    for f in FACTORS:
        variants["all but " + f] = tuple(x for x in FACTORS if x != f)
    # The pace model's own table leaves per-bite part drops out: the same three rows that way.
    variants["no drops: none"] = ("nodrops",)
    variants["no drops: scarce"] = ("nodrops", "scarce")
    variants["no drops: all 4"] = ("nodrops",) + FACTORS
    result = {"seeds": seeds, "target_min": TARGET, "players": {}}
    for player in PLAYERS:
        table = {}
        raw = {}
        for name, on in variants.items():
            raw[name] = [play(player, s, on) for s in range(seeds)]
            table[name] = summary(raw[name])
        # Paired differences on the same seeds.
        def paired(a, b):
            d = [x["gate"] - y["gate"] for x, y in zip(raw[a], raw[b]) if x and y]
            return {"median": median(d), "p10": pct(d, 10), "p90": pct(d, 90)} if d else {}
        table["_alone"] = {f: paired("only " + f, "none") for f in FACTORS}
        table["_removed"] = {f: paired("all four", "all but " + f) for f in FACTORS}
        table["_all"] = paired("all four", "none")
        result["players"][player] = table
    return result


def check(result):
    problems = []
    for player, table in result["players"].items():
        if table["all four"].get("stalled", 1):
            problems.append(f"{player}: a combined run stalled")
        if abs(sum(v["median"] for v in table["_removed"].values())) > 4 * abs(table["_all"]["median"]) + 30:
            problems.append(f"{player}: the factors do not add up to anything like the total")
    direct = result["players"]["direct"]
    if not TARGET[0] <= direct["all four"]["median"] <= TARGET[1]:
        problems.append("direct, all four: the median leaves 3.5 to 5 hours")
    for player, table in result["players"].items():
        biggest = max(table["_removed"], key=lambda f: table["_removed"][f]["median"])
        if biggest != "build":
            problems.append(f"{player}: the largest of the four delays is now {biggest}, the report says manual build waits")
        if table["all four"]["cash_wait"] < 3 * table["all four"]["parts_wait"]:
            problems.append(f"{player}: cubes are no longer the main wait")
    if result["players"]["focused"]["all four"]["p90"] >= TARGET[0]:
        problems.append("focused: no longer under 3.5 hours")
    if abs(direct["no drops: none"]["median"] - 219.3) > 0.2:
        problems.append("the pace model's direct route no longer reads 219.3 minutes")
    return problems


def show(result):
    print(f"Minutes of active play to the 15% gate. {result['seeds']} seeds per row, paired. Target {TARGET[0]:.0f} to {TARGET[1]:.0f} (3.5 to 5 h).")
    for player, table in result["players"].items():
        print(f"\nPlayer: {player}")
        print("Variant             p10  median    p90    p99    max depart  under inside   over | Parts-wait cash-wait build-wait   digs-min | slowest purchase (median wait, share of runs)")
        for name, s in table.items():
            if name.startswith("_"):
                continue
            if "median" not in s:
                print(f"{name:17} all {s['runs']} runs stalled")
                continue
            print(f"{name:17} {s['p10']:5.0f} {s['median']:7.1f} {s['p90']:6.0f} {s['p99']:6.0f} {s['max']:6.0f} {s['depart_median']:6.1f} {s['under']:6.0%} {s['inside']:6.0%} {s['over']:6.0%} |"
                  f" {s['parts_wait']:9.1f} {s['cash_wait']:9.1f} {s['build_wait']:10.1f} {s['dig_min']:10.1f} | {s['worst_buy']} ({s['worst_buy_min']:.1f} min, {s['worst_buy_share']:.0%})"
                  + (f"  stalled {s['stalled']}" if s["stalled"] else ""))
        print("Each delay alone, minutes added to the gate (median, p10 to p90): " + ", ".join(
            f"{f} {v['median']:+.1f} ({v['p10']:+.1f} to {v['p90']:+.1f})" for f, v in table["_alone"].items()))
        print("Each delay taken out of all four, minutes it was costing:           " + ", ".join(
            f"{f} {v['median']:+.1f} ({v['p10']:+.1f} to {v['p90']:+.1f})" for f, v in table["_removed"].items()))
        print(f"All four together: {table['_all']['median']:+.1f} ({table['_all']['p10']:+.1f} to {table['_all']['p90']:+.1f})")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--seeds", type=int, default=200)
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    result = measure(args.seeds)
    if args.json:
        print(json.dumps(result, indent=1))
    else:
        show(result)
    if args.check:
        problems = check(result)
        for p in problems:
            print("CHECK FAILED: " + p)
        sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
