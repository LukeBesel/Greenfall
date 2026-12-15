#!/usr/bin/env python3
"""F017: what buying the hover-sled costs and saves in the six-yard pacing model.

Subclasses tools/verdance_pace.py (not edited) so that a run can buy the sled
at a named milestone, or the first time the wallet holds the price with the
next bill still covered. Riding replaces boosting on foot only for walks the
real motor says the sled wins (trip times from tests/test_fable_017.gd).

    python3 tools/fable/f017/sled_pace.py TRIP_LOG [--check]
"""
import json
import sys
from dataclasses import replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import verdance_pace as vp  # noqa: E402


def load(path):
    trips, prices, named = [], [], []
    for line in open(path, errors="replace"):
        if not line.startswith("[f017] {"):
            continue
        d = json.loads(line[7:])
        if d["tag"] == "trip":
            trips.append(d)
        elif d["tag"] == "prices":
            prices = d["cubes"]
        elif d["tag"] == "named":
            named.append(d)
    if not trips or not prices:
        sys.exit("no [f017] trip lines in " + str(path) + " (run tools/fable/f017/sweep.sh)")
    return trips, prices, named


def trip_seconds(trips, metres, column, tread=0):
    """Linear interpolation over the measured distances at the nearest measured tread level."""
    level = min({t["tread"] for t in trips}, key=lambda lv: abs(lv - tread))
    rows = sorted((t for t in trips if t["tread"] == level), key=lambda t: t["m"])
    if metres <= rows[0]["m"]:
        return rows[0][column] * metres / rows[0]["m"]
    for a, b in zip(rows, rows[1:]):
        if metres <= b["m"]:
            k = (metres - a["m"]) / (b["m"] - a["m"])
            return a[column] + k * (b[column] - a[column])
    return rows[-1][column] * metres / rows[-1]["m"]


class SledRun(vp.Run):
    """buy_at: a milestone name, "spare" (first milestone where the price is in hand) or None."""

    def __init__(self, route, trips, prices, buy_at=None, levels=1, mount_s=4.0):
        self.trips, self.prices, self.buy_at, self.want, self.mount_s = trips, prices, buy_at, levels, mount_s
        self.sled = 0
        self.sled_wait = 0.0
        self.sled_at = None
        self.ride_saved_s = 0.0
        self.busy = False
        super().__init__(route)

    def walk(self, metres):
        foot = super().walk(metres)
        # A ride starts and ends at the parked sled, so only a leg the sled
        # wins against a boosted walker counts. Bale runs stay on foot.
        if not self.sled or metres < crossover(self.trips, self.sled):
            return foot
        tread = self.tech.get("tread_speed", 0)
        # The model's walker boosts for a share of the way. Give the rider the same share.
        share = self.r.boost
        on_foot = share * trip_seconds(self.trips, metres, "tier0", tread) + (1 - share) * trip_seconds(self.trips, metres, "walk", tread)
        riding = share * trip_seconds(self.trips, metres, f"tier{self.sled}", tread) + (1 - share) * trip_seconds(self.trips, metres, "walk", tread) / vp_speed_mult(self.sled)
        riding += self.mount_s
        if riding >= on_foot:
            return foot
        self.ride_saved_s += on_foot - riding
        return foot * riding / on_foot

    def mark(self, name):
        super().mark(name)
        if self.busy or self.sled >= self.want or self.buy_at is None:
            return
        price = self.prices[self.sled]
        if self.buy_at == "spare":
            if self.money < price:
                return
        elif name != self.buy_at and self.sled == 0:
            return
        elif self.sled > 0 and self.money < price:
            return
        self.busy = True
        start = self.time
        self.buy(f"Hover Sled {self.sled + 1}", {"cubes": price})
        self.sled_wait += self.time - start - 0.5
        self.sled += 1
        if self.sled_at is None:
            self.sled_at = self.time
        self.busy = False


def crossover(trips, tier):
    """Shortest measured distance from which the sled beats boosting on foot."""
    for m in range(20, 2000, 5):
        if trip_seconds(trips, m, f"tier{tier}") < trip_seconds(trips, m, "tier0"):
            return m
    return 1e9


def vp_speed_mult(tier):
    """HoverSled.TIERS speed_mult, read from the game's source."""
    import re
    text = (vp.ROOT / "player" / "vehicle.gd").read_text()
    return [float(m) for m in re.findall(r'\{"speed_mult": ([0-9.]+)', text)][tier - 1]


def crew_times(run):
    return {k: v for k, v in run.times.items() if k.split(" ")[0] in ("scoopie", "haulbug") or k.startswith("Auto ")}


def compare(route, trips, prices, buy_at, levels=1):
    base = vp.Run(route).play()
    run = SledRun(route, trips, prices, buy_at, levels).play()
    slips = [run.times[k] - t for k, t in crew_times(base).items() if k in run.times and t > (run.sled_at or 1e9) - 1e-6]
    return {
        "buy_at": buy_at or "never", "bought": run.sled, "at_min": run.sled_at,
        "wait_min": run.sled_wait, "depart": run.times["Orbital drive"], "base_depart": base.times["Orbital drive"],
        "delay_min": run.times["Orbital drive"] - base.times["Orbital drive"],
        "gate_delay_min": run.times["gate"] - base.times["gate"],
        "crew_slip_max": max(slips, default=0.0), "crew_slip_n": sum(1 for s in slips if s > 0.26),
        "ride_saved_min": run.ride_saved_s / 60, "woken_at": sum(1 for h in vp.HUBS[1:] if run.times.get(h["name"], 1e9) <= (run.sled_at or -1)),
    }


def main():
    args = sys.argv[1:]
    trips, prices, named = load(args[0])
    direct = vp.Route()
    print("### Trips on the real motor (seconds, start to stop, Tread Speed 0)\n")
    print("| Metres | Walk | Boost on foot | Sled 1 | Sled 2 | Sled 3 | Sled 1 saves |")
    print("|---:|---:|---:|---:|---:|---:|---:|")
    for t in sorted((t for t in trips if t["tread"] == 0), key=lambda t: t["m"]):
        print(f'| {t["m"]:.0f} | {t["walk"]:.1f} | {t["tier0"]:.1f} | {t["tier1"]:.1f} | {t["tier2"]:.1f} | {t["tier3"]:.1f} | {t["tier0"] - t["tier1"]:+.1f} |')
    print(f"\nThe sled overtakes a boosted walker at about {crossover(trips, 1)} m.")
    print("\n### Named trips\n")
    print("| Trip | Metres | Boost on foot | Sled 1 | Saved |")
    print("|---|---:|---:|---:|---:|")
    for n in named:
        a, b = trip_seconds(trips, n["m"], "tier0"), trip_seconds(trips, n["m"], "tier1")
        print(f'| {n["what"]} | {n["m"]:.0f} | {a:.1f} s | {b:.1f} s | {a - b:+.1f} s |')
    milestones = ["haulbug 1", "Base level 2", "Both banks"] + [h["name"] for h in vp.HUBS[1:]] + ["gate"]
    rows = []
    for style, changes in {"direct": {}, "focused": {"aim": 8, "boost": 0.8, "explore": 5, "active": 0.8},
                           "exploring": {"aim": 16, "boost": 0.2, "explore": 10, "active": 0.52, "extras": True}}.items():
        route = replace(direct, name=style, **changes)
        print(f"\n### Buying sled level 1 ({prices[0]:,.0f} cubes), {style} player\n")
        print("| Bought at | Minute | Bases awake | Saving up (min) | Departure moves by (min) | Crew purchases later | Worst crew slip (min) | Riding saves (min) |")
        print("|---|---:|---:|---:|---:|---:|---:|---:|")
        for m in milestones + ["spare"]:
            try:
                c = compare(route, trips, prices, m)
            except RuntimeError as error:
                print(f"| {m} | stalls: {error} |")
                rows.append((style, m, None))
                continue
            rows.append((style, m, c))
            at = f'{c["at_min"]:.1f}' if c["at_min"] is not None else "never"
            print(f'| {m} | {at} | {c["woken_at"]} | {c["wait_min"]:.1f} | {c["delay_min"]:+.1f} | {c["crew_slip_n"]} | {c["crew_slip_max"]:.1f} | {c["ride_saved_min"]:.2f} |')
        full = compare(route, trips, prices, "spare", 3)
        rows.append((style, "spare x3", full))
        print(f'\nAll three levels when spare: {full["bought"]} bought before departure, departure moves by {full["delay_min"]:+.1f} min.')
    if "--check" in args:
        check(rows, trips, prices)


def check(rows, trips, prices):
    """The claims of docs/fable/F017.md. Exit 1 when one no longer holds."""
    bad = []
    by = {(s, m): c for s, m, c in rows}
    for style in ("direct", "focused", "exploring"):
        spare = by[(style, "spare")]
        if spare is None or spare["delay_min"] > 8.0:
            bad.append(f"{style}: buying when the price is spare moves departure by more than 8 min")
        late = by[(style, "Signal Heights")]
        if late is None or late["delay_min"] > 5.0:
            bad.append(f"{style}: buying with three bases awake moves departure by more than 5 min")
        if spare is not None and spare["ride_saved_min"] > 0.05:
            bad.append(f"{style}: the sled now saves time on the main path after it is affordable (update docs/fable/F017.md)")
        early = by[(style, "haulbug 1")]
        if early is not None and early["delay_min"] < 60.0:
            bad.append(f"{style}: saving 10,000 right after the first Haul Bug costs under an hour now (update docs/fable/F017.md)")
    if not (trip_seconds(trips, 50, "tier1") > trip_seconds(trips, 50, "tier0")):
        bad.append("the sled wins a 50 m bale run")
    if not (trip_seconds(trips, 1900, "tier0") - trip_seconds(trips, 1900, "tier1") > 30):
        bad.append("the sled saves under 30 s on the longest walk")
    if prices != [10000.0, 15000.0, 90000.0]:
        bad.append(f"prices changed: {prices}")
    print("\n[f017-check]", "PASS" if not bad else "FAIL: " + "; ".join(bad))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
