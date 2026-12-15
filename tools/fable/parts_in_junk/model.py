#!/usr/bin/env python3
"""Parts found in the junk, with no digging: Lucas's rule of 15 Dec 2026 on the Verdance pace model.

Only Lumi's scoop and one dedicated finder robot find Parts. Cleaners, haulers and base keepers
never do. tools/verdance_pace.py is used as a library and is not changed: JunkRun takes each
step's Parts income apart and puts the new rule's income in its place.

  python3 tools/fable/parts_in_junk/model.py            # today against the proposed rates
  python3 tools/fable/parts_in_junk/model.py --tune     # the search that chose them
  python3 tools/fable/parts_in_junk/model.py --seeds 200
"""
import argparse
import sys
from dataclasses import dataclass, replace
from math import ceil, floor
from pathlib import Path
from random import Random
from statistics import median

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import verdance_pace as vp  # noqa: E402

BITE = vp.PartDrops.BITE  # units of junk in one scoop bite


@dataclass(frozen=True)
class Rule:
    """The proposed parts-in-junk roll."""
    lumi_chance: float = 0.0  # chance that one bite of Lumi's scoop turns up Parts
    lumi_parts: int = 1  # Parts paid when it does
    finder_chance: float = 0.0  # the same per bite-sized unit the finder robot sifts
    finder_parts: int = 1
    finder_cubes: int = 150  # first finder; grows like every robot (data/robots.json cost_growth)
    finder_speed: float = 1.0  # sifting rate against a Scoopie's scooping rate
    finders: str = "yard"  # "home": one at Landing Yard. "yard": one with each yard's Haul Bug
    hub_bonus: float = 0.0  # extra share of Parts per woken far base (today's salvage has 0.5)


class JunkRun(vp.Run):
    def __init__(self, route, rule, seed=0):
        self.rule = rule
        self.rng = Random(seed)
        self.finder_at = []  # yard of each finder robot
        self.ledger = {"lumi": 0.0, "finder": 0.0, "removed": 0.0}
        self.lumi_bites = self.finder_bites = 0.0
        super().__init__(route, drop_seed=None)

    def roll(self, bites, chance, parts):
        whole = floor(bites)
        hits = sum(self.rng.random() < chance for _ in range(whole)) if whole < 400 else round(whole * chance)
        return hits * parts

    def advance_work(self, dt, work, moving):
        parts, clean, manual, woken = self.parts, sum(self.clean), self.manual, self.woken
        super().advance_work(dt, work, moving)
        # Everything Parts-shaped the step paid is today's rule: Lumi's flat salvage and the
        # salvage of every newly cleaned cell, most of them cleaned by robots and keepers.
        self.ledger["removed"] += self.parts - parts
        self.parts = parts
        rule = self.rule
        boost = 1 + rule.hub_bonus * woken
        volume = (self.manual - manual) * vp.PLAYER_VOLUME
        self.lumi_bites += volume / BITE * self.r.parts
        got = self.roll(self.lumi_bites, rule.lumi_chance, rule.lumi_parts) * boost
        self.lumi_bites -= floor(self.lumi_bites)
        self.ledger["lumi"] += got
        self.parts += got
        if moving or not self.finder_at:
            return
        bot = vp.ROBOTS["scoopie"]["stats"]
        mk = vp.data("robots")["tiers"][self.tier]["mult"]
        region = self.r.land / vp.PLANET["globe"]["hub_count"]
        for yard in self.finder_at:
            if self.clean[yard] >= region:
                continue  # nothing left to sift there
            units = dt * 60 * bot["scoop_rate"] * 0.35 * 0.9 * mk * self.r.uptime * rule.finder_speed
            self.finder_bites += units / BITE
        got = self.roll(self.finder_bites, rule.finder_chance, rule.finder_parts) * boost
        self.finder_bites -= floor(self.finder_bites)
        self.ledger["finder"] += got
        self.parts += got

    def robot(self, robot):
        super().robot(robot)
        rule = self.rule
        if robot != "haulbug" or not rule.finder_chance:
            return
        if rule.finders == "home" and self.finder_at:
            return
        growth = vp.data("robots")["cost_growth"]
        price = {"cubes": vp.round_price(rule.finder_cubes * growth ** len(self.finder_at))}
        self.buy(f"finder {len(self.finder_at) + 1}", price)  # no Parts: it is how Parts are found
        self.finder_at.append(self.here)


def routes():
    """The pace model's own named players, plus two who scoop less than its 65% of the time."""
    return {"direct": vp.Route(), "one arm": vp.Route(fabricator=vp.FAB["unlock_site"]),
            "bridge first": vp.Route(repair_first=True), "light scooper (35%)": vp.Route(active=0.35),
            "robot watcher (15%)": vp.Route(active=0.15)}


GATES = ["Scoopie", "haulbug 1", "Base level 2", "Bridge", "Arrive " + vp.HUBS[1]["name"], vp.HUBS[1]["name"],
         vp.HUBS[2]["name"], "Research Desk", vp.HUBS[3]["name"], vp.HUBS[4]["name"], vp.HUBS[5]["name"],
         "Mk II cleaners", "gate", "Orbital drive"]


def today(route, seed):
    return vp.Run(route, drop_seed=seed).play()


def proposed(route, rule, seed):
    return JunkRun(route, rule, seed).play()


def summary(runs):
    out = {g: median(r.times[g] for r in runs if g in r.times) for g in GATES if any(g in r.times for r in runs)}
    out["Parts-only wait"] = median(r.parts_wait for r in runs)
    out["cubes-only wait"] = median(r.cash_wait for r in runs)
    out["Parts left"] = median(r.parts for r in runs)
    out["Parts spent"] = median(r.spent_parts for r in runs)
    return out


def score(base, new):
    """Minutes off today's pacing, worst gate first: the largest gap, then the mean gap."""
    gaps = [abs(new[g] - base[g]) for g in GATES if g in base and g in new]
    return max(gaps) + sum(gaps) / len(gaps) + abs(new["Parts-only wait"] - base["Parts-only wait"]) * 0.25


def tune(seeds):
    """Every rule against today, over all five players. Lowest total score first."""
    players = routes()
    base = {k: summary([today(r, s) for s in range(seeds)]) for k, r in players.items()}
    rows = []
    for finders in ("home", "yard"):
        for lumi in (0.20, 0.24, 0.26, 0.28, 0.30, 0.32, 0.34, 0.40):
            for finder in (0.0, 0.10, 0.20, 0.30, 0.50):
                if finders == "yard" and not finder:
                    continue
                rule = Rule(lumi_chance=lumi, finder_chance=finder, finders=finders)
                try:
                    new = {k: summary([proposed(r, rule, s) for s in range(seeds)]) for k, r in players.items()}
                except RuntimeError:
                    continue  # stalled: a Parts price was never met inside the model's 15 hours
                rows.append((sum(score(base[k], new[k]) for k in players), rule, new))
    rows.sort(key=lambda r: r[0])
    return base, rows


# Chosen from --tune: see docs/fable/PARTS_IN_JUNK.md for why.
CHOSEN = Rule(lumi_chance=0.30, finder_chance=0.10, finders="home")
# The same average paid the way today's scoop drops pay (rarely, 5 to 200 Parts at a time).
LUMPY = Rule(lumi_chance=0.30 / 18.56, lumi_parts=18.56, finder_chance=0.10, finders="home")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seeds", type=int, default=40)
    ap.add_argument("--tune", action="store_true")
    ap.add_argument("--lumpy", action="store_true", help="compare small steady finds with rare large ones")
    args = ap.parse_args()
    if args.tune:
        base, rows = tune(min(args.seeds, 12))
        names = list(base)
        print("cells: minutes to the 15% gate / minutes waiting on Parts alone / Parts left over")
        print(f"{'score':>6} finders lumi finder | " + " | ".join(names))
        print(f"{'today':>25} | " + " | ".join(
            f"{b['gate']:.0f}/{b['Parts-only wait']:.0f}/{b['Parts left']:.0f}" for b in base.values()))
        for s, rule, new in rows[:20]:
            print(f"{s:6.1f} {rule.finders:5} {rule.lumi_chance:5.2f} {rule.finder_chance:5.2f}  | " + " | ".join(
                f"{n['gate']:.0f}/{n['Parts-only wait']:.0f}/{n['Parts left']:.0f}" for n in new.values()))
        return
    if args.lumpy:
        for label, rule in (("steady", CHOSEN), ("lumpy", LUMPY)):
            runs = [proposed(vp.Route(), rule, s) for s in range(args.seeds)]
            for g in ("Scoopie", "haulbug 1", "Base level 2", "Bridge", "gate"):
                t = sorted(r.times[g] for r in runs)
                print(f"{label:7} {g:14} fastest {t[0]:6.1f}  median {median(t):6.1f}  slowest {t[-1]:6.1f}")
        return
    for name, route in routes().items():
        report(name, route, CHOSEN, args.seeds)


def report(name, route, rule, seeds):
    old = [today(route, s) for s in range(seeds)]
    new = [proposed(route, rule, s) for s in range(seeds)]
    a, b = summary(old), summary(new)
    print(f"\n{name}: {seeds} seeds, median active minutes")
    print(f"{'checkpoint':24} {'today':>8} {'proposed':>9} {'change':>7}")
    for g in list(GATES) + ["Parts-only wait", "cubes-only wait", "Parts spent", "Parts left"]:
        if g in a and g in b:
            print(f"{g:24} {a[g]:8.1f} {b[g]:9.1f} {b[g] - a[g]:+7.1f}")
    led = {k: median(r.ledger[k] for r in new) for k in new[0].ledger}
    print(f"Parts found by Lumi {led['lumi']:.0f}, by finder robots {led['finder']:.0f} "
          f"({median(len(r.finder_at) for r in new):.0f}); today's scoop and cell salvage taken out {led['removed']:.0f}")


if __name__ == "__main__":
    main()
