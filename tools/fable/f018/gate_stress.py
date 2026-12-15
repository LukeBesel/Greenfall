#!/usr/bin/env python3
"""F018: stress the 15% gate and say where the minutes went.

Runs the six-yard pacing model (tools/verdance_pace.py, not edited) for many
seeded players and worlds, each once plain and once with stress: long detours,
visits to optional towns and paused Fabricator orders. Every simulated minute
is booked to exactly one cause, so a delay can be split into money, geography,
bridge and drive prerequisites. Simulated play, not a human walkthrough.

    python3 tools/fable/f018/gate_stress.py [--seeds N] [--check] [--worst K] [--trace SEED]
"""
import sys
from collections import defaultdict
from contextlib import contextmanager
from dataclasses import replace
from pathlib import Path
from random import Random

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import verdance_pace as vp  # noqa: E402

CAUSES = ["opening", "cleanup", "money_cubes", "money_parts", "shopping", "geography", "bridge", "drive", "detour", "optional_town"]
GROUPS = {"money": ["money_cubes", "money_parts"], "geography": ["geography", "detour", "optional_town"],
          "bridge": ["bridge"], "drive": ["drive"], "cleanup": ["cleanup"], "other": ["opening", "shopping"]}
# Bills on the way to a ship that can leave: the rocket chain and the drive itself.
DRIVE_BILLS = ("Orbital drive", "Rocket", "First rocket", "Tower II", "Research Desk", "Scoop Beam")
LIMIT = 900  # verdance_pace raises past this many minutes


class StressRun(vp.Run):
    def __init__(self, route, plan=None):
        self.cause = dict.fromkeys(CAUSES, 0.0)
        self.stack = ["cleanup"]
        self.buying = None
        self.travelling = False
        self.plan = plan or {}
        self.in_event = False
        self.paused_orders = 0
        self.wait_for = defaultdict(float)
        super().__init__(route)
        self.cause["opening"] = self.time

    @contextmanager
    def during(self, cause):
        self.stack.append(cause)
        try:
            yield
        finally:
            self.stack.pop()

    def advance_work(self, dt, work, moving):
        if self.buying:
            name, cubes, parts = self.buying
            if self.money >= cubes and self.parts >= parts:
                key = "shopping"
            elif name == "Bridge":
                key = "bridge"
            elif name.startswith(DRIVE_BILLS):
                key = "drive"
            else:
                key = "money_parts" if self.money >= cubes else "money_cubes"
            if key != "shopping":
                self.wait_for[name] += dt
        elif self.travelling:
            key = "geography"
        else:
            key = self.stack[-1]
        self.cause[key] += dt
        super().advance_work(dt, work, moving)

    def buy(self, name, cost, *, wake=None, keep=None, story_bench=False):
        outer = self.buying
        self.buying = (name, cost.get("cubes", 0) + (keep or {}).get("cubes", 0), cost.get("parts", 0) + (keep or {}).get("parts", 0))
        try:
            super().buy(name, cost, wake=wake, keep=keep, story_bench=story_bench)
        finally:
            self.buying = outer

    def bellford(self):
        with self.during("bridge"):
            super().bellford()

    def station(self, i):
        self.travelling = True
        super().station(i)

    def mark(self, name):
        if name.startswith("Arrive "):
            self.travelling = False
        super().mark(name)
        if self.in_event or name not in self.plan:
            return
        self.in_event = True
        buying, self.buying = self.buying, None
        for kind, amount in self.plan[name]:
            if kind == "detour":
                # He wanders. The crews keep working, he does not.
                with self.during("detour"):
                    self.advance(amount, False)
            elif kind == "town":
                self.optional_town()
        self.buying = buying
        self.in_event = False

    def optional_town(self):
        """Fly to a town off the main path, set its yard up, clean its first blocks, fly back."""
        with self.during("optional_town"):
            self.advance(1, False)
            for building in vp.RULES["build"]:
                self.buy(f"optional {building}", vp.RULES["yard"][building])
            self.robot("scoopie")
            start = self.manual
            while self.manual - start < vp.RULES["clean_hexes"]:
                self.advance()
            self.advance(1, False)

    def start_order(self):
        had = self.assembly
        super().start_order()
        pause = self.plan.get("order_pause", 0.0)
        if pause and not had and self.assembly:
            # The order sits while he is away from the table (a save, a trip).
            self.seconds_left += pause * 60
            self.paused_orders += 1


def draw(seed, stress):
    """One player and one world, and the stress laid on them."""
    rng = Random(seed)
    route = replace(
        vp.Route(), name=f"seed {seed}",
        land=rng.randrange(8000, 10001), boost=rng.uniform(0.2, 0.85), aim=rng.uniform(8, 16),
        explore=rng.uniform(5, 10), active=rng.uniform(0.5, 0.85), parts=rng.uniform(0.65, 1.25),
        sales=rng.uniform(0.55, 0.9), uptime=rng.uniform(0.7, 0.9), crew=rng.choice([1, 2, 2, 3]),
        manual_first=rng.choice([0, 1, 1, 2, 4]), gear=rng.random() < 0.8,
        fabricator=rng.choice(["", "", vp.FAB["unlock_site"], "signal_heights"]),
        early_haul=rng.random() < 0.5, repair_first=rng.random() < 0.25)
    plan = {}
    srng = Random(seed * 7919 + 1)
    spots = ["haulbug 1", "Base level 2", "Both banks"] + ["Arrive " + h["name"] for h in vp.HUBS[1:]] + [h["name"] for h in vp.HUBS[1:]]
    detours = [(srng.choice(spots), srng.uniform(3, 20)) for _ in range(srng.randrange(0, 5))]
    towns = [srng.choice([h["name"] for h in vp.HUBS[2:]]) for _ in range(srng.randrange(0, 3))]
    pause = srng.choice([0, 0, 2, 5, 10])
    if stress:
        for spot, minutes in detours:
            plan.setdefault(spot, []).append(("detour", minutes))
        for spot in towns:
            plan.setdefault(spot, []).append(("town", 0))
        plan["order_pause"] = pause
    return route, plan, {"detours": len(detours), "detour_min": sum(m for _, m in detours), "towns": len(towns), "pause": pause}


def play(seed, stress):
    route, plan, meta = draw(seed, stress)
    run = StressRun(route, plan)
    try:
        run.play()
        stalled = ""
    except RuntimeError as error:
        stalled = str(error)
    return run, meta, stalled


def grouped(cause):
    return {g: sum(cause[c] for c in members) for g, members in GROUPS.items()}


def pct(values, q):
    values = sorted(values)
    return values[min(len(values) - 1, int(q * len(values)))] if values else float("nan")


def main():
    args = sys.argv[1:]
    seeds = int(args[args.index("--seeds") + 1]) if "--seeds" in args else 300
    if "--trace" in args:
        seed = int(args[args.index("--trace") + 1])
        run, meta, stalled = play(seed, True)
        print(meta, stalled or "")
        for t, event, share, money, parts in run.log:
            print(f"  {t:6.1f}m {event:28} {share:5.2f}% {int(money):11,} cubes {int(parts):6,} Parts")
        print({k: round(v, 1) for k, v in run.cause.items()})
        print("longest waits:", sorted(((round(v, 1), k) for k, v in run.wait_for.items()), reverse=True)[:6])
        return
    rows, stalls = [], []
    for seed in range(1, seeds + 1):
        plain, meta, s0 = play(seed, False)
        hard, _, s1 = play(seed, True)
        for which, run, stalled in (("plain", plain, s0), ("stress", hard, s1)):
            total = sum(run.cause.values())
            if abs(total - run.time) > 1e-6:
                sys.exit(f"seed {seed} {which}: {total:.3f} minutes booked, {run.time:.3f} played")
            if stalled:
                stalls.append((seed, which, stalled, grouped(run.cause), run.wait_for))
        if not s0 and not s1:
            rows.append((seed, meta, plain, hard))
    n = len(rows)
    print(f"{seeds} seeded players and worlds, each plain and stressed. {n} pairs finished, {len(stalls)} runs stalled (over {LIMIT} min).\n")
    print("### Minutes to the 15% gate and to departure\n")
    print("| Run | Gate p10 | p50 | p90 | Departure p10 | p50 | p90 | Departs inside 210 to 300 | Under 210 | Over 300 |")
    print("|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
    for label, pick in (("plain", 2), ("stressed", 3)):
        gate = [r[pick].times["gate"] for r in rows]
        dep = [r[pick].times["Orbital drive"] for r in rows]
        inside = sum(210 <= d <= 300 for d in dep)
        print(f"| {label} | {pct(gate, .1):.0f} | {pct(gate, .5):.0f} | {pct(gate, .9):.0f} | {pct(dep, .1):.0f} | {pct(dep, .5):.0f} | {pct(dep, .9):.0f} | "
              f"{inside / n:.0%} | {sum(d < 210 for d in dep) / n:.0%} | {sum(d > 300 for d in dep) / n:.0%} |")
    print("\n### Where the minutes go (mean minutes to departure, share of the run)\n")
    print("| Cause | Plain | Share | Stressed | Share | Stress adds (mean) | p90 | Worst |")
    print("|---|---:|---:|---:|---:|---:|---:|---:|")
    for g in GROUPS:
        a = [grouped(r[2].cause)[g] for r in rows]
        b = [grouped(r[3].cause)[g] for r in rows]
        d = [y - x for x, y in zip(a, b)]
        ta = sum(r[2].time for r in rows)
        tb = sum(r[3].time for r in rows)
        print(f"| {g} | {sum(a) / n:.1f} | {sum(a) / ta:.0%} | {sum(b) / n:.1f} | {sum(b) / tb:.0%} | {sum(d) / n:+.1f} | {pct(d, .9):+.1f} | {max(d):+.1f} |")
    total = [r[3].time - r[2].time for r in rows]
    print(f"| **departure** | {sum(r[2].time for r in rows) / n:.1f} | | {sum(r[3].time for r in rows) / n:.1f} | | {sum(total) / n:+.1f} | {pct(total, .9):+.1f} | {max(total):+.1f} |")
    print("\n### The gate itself: 15% reached, then the drive\n")
    lag_a = [r[2].times["Orbital drive"] - r[2].times["gate"] for r in rows]
    lag_b = [r[3].times["Orbital drive"] - r[3].times["gate"] for r in rows]
    early = sum(r[3].times["gate"] < r[3].times[vp.HUBS[-1]["name"]] for r in rows)
    print(f"Minutes from 15% clean to the Mk V drive paid: plain p50 {pct(lag_a, .5):.1f}, p90 {pct(lag_a, .9):.1f}; stressed p50 {pct(lag_b, .5):.1f}, p90 {pct(lag_b, .9):.1f}, worst {max(lag_b):.1f}.")
    print(f"15% is reached before the sixth base is awake in {early / n:.0%} of stressed runs (the percentage alone does not open the way).")
    print("\n### What each stressor costs (stressed minus plain, same seed)\n")
    print("| Stressor | Runs | Departure moves by (mean) | Per unit |")
    print("|---|---:|---:|---:|")
    for label, key, unit in (("detours", "detour_min", "per detour minute"), ("optional towns", "towns", "per town"), ("order pause", "pause", "per paused minute")):
        only = [r for r in rows if r[1][key] > 0 and all(r[1][k] == 0 for k in ("detour_min", "towns", "pause") if k != key)]
        if not only:
            print(f"| {label} alone | 0 | n/a | n/a |")
            continue
        delta = [r[3].time - r[2].time for r in only]
        units = sum(r[1][key] for r in only)
        print(f"| {label} alone | {len(only)} | {sum(delta) / len(only):+.1f} | {sum(delta) / units:+.2f} min {unit} |")
    worst = int(args[args.index("--worst") + 1]) if "--worst" in args else 5
    print(f"\n### The {worst} largest delays\n")
    print("| Seed | Plain | Stressed | Delay | Detours (min) | Towns | Order pause | Largest share of the delay | Longest single wait |")
    print("|---:|---:|---:|---:|---:|---:|---:|---|---|")
    for seed, meta, plain, hard in sorted(rows, key=lambda r: r[2].time - r[3].time)[:worst]:
        d = {g: grouped(hard.cause)[g] - grouped(plain.cause)[g] for g in GROUPS}
        top = max(d, key=d.get)
        wait = max(hard.wait_for.items(), key=lambda kv: kv[1], default=("none", 0))
        print(f"| {seed} | {plain.time:.0f} | {hard.time:.0f} | {hard.time - plain.time:+.0f} | {meta['detours']} ({meta['detour_min']:.0f}) | {meta['towns']} | {meta['pause']} | "
              f"{top} {d[top]:+.0f} | {wait[0]} {wait[1]:.0f} min |")
    if stalls:
        print("\n### Stalled runs\n")
        print("| Seed | Run | Where | Largest cause | Longest single wait |")
        print("|---:|---|---|---|---|")
        for seed, which, why, g, waits in stalls[:20]:
            top = max(g, key=g.get)
            wait = max(waits.items(), key=lambda kv: kv[1], default=("none", 0))
            print(f"| {seed} | {which} | {why[:70]} | {top} {g[top]:.0f} min | {wait[0]} {wait[1]:.0f} min |")
    if "--check" in args:
        bad = []
        if n < seeds * 0.9:
            bad.append(f"only {n} of {seeds} pairs finished")
        if any(r[3].time + 1e-6 < r[2].time - 15 for r in rows):
            bad.append("a stressed run left more than 15 min before its plain twin")
        a, _, _ = play(7, True)
        b, _, _ = play(7, True)
        if a.cause != b.cause or a.times != b.times:
            bad.append("seed 7 is not deterministic")
        print("\n[f018-check]", "PASS" if not bad else "FAIL: " + "; ".join(bad))
        sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
