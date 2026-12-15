#!/usr/bin/env python3
"""F014: the [f014] lines of a tests/test_fable_014.gd run as tables.

    python3 tools/fable/f014/table.py LOG

Sustainable = the largest crew of cleaners whose queue grows by no more
than a quarter of a bale a minute over the measured eight minutes.
"""
import json
import sys

MK = ["Mk I", "Mk II", "Mk III", "Mk IV"]
SLACK = 0.25


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    runs = {}
    for line in open(sys.argv[1], encoding="utf-8", errors="replace"):
        if line.startswith("[f014] {"):
            d = json.loads(line[7:])
            runs[(int(d["scoopie_tier"]), int(d["driver_tier"]), int(d["ring"]), int(d["scoopies"]), int(d["drivers"]))] = d
    tiers = sorted({k[:2] for k in runs})
    rings = sorted({k[2] for k in runs})
    crews = sorted({k[3] for k in runs})

    def sustain(st, dt, ring, drivers):
        best = 0
        for n in crews:
            d = runs.get((st, dt, ring, n, drivers))
            if not d or d["idle_scoopie"] > 0.05:
                continue  # the band ran out of junk: not a steady state
            if d["queue_growth_min"] <= SLACK and d["pressed_min"] > 0:
                best = n
            else:
                break
        return best

    print("| Scoopies | Haul Bugs | Metres to the junk | Bales a Scoopie presses a minute | One driver's limit (bales a minute) | Scoopies one driver sustains | Two drivers sustain |")
    print("|---|---|---:|---:|---:|---:|---:|")
    for st, dt in tiers:
        for ring in rings:
            one = runs.get((st, dt, ring, 1, 1))
            top = runs.get((st, dt, ring, crews[-1], 1))
            if not one or one["pressed_min"] <= 0:
                continue
            print("| %s | %s | %d | %.1f | %.1f | %d | %d |" % (MK[st], MK[dt], one["metres"], one["pressed_min"], top["hauled_min"],
                sustain(st, dt, ring, 1), sustain(st, dt, ring, 2)))
    print()
    print("| Tiers | Metres | Crew now | +1 Scoopie: cubes a minute sold | +1 Haul Bug: cubes a minute sold | Better buy |")
    print("|---|---:|---|---:|---:|---|")
    for st, dt in tiers:
        for ring in rings:
            for n in crews[:-1]:
                a = runs.get((st, dt, ring, n, 1))
                more = runs.get((st, dt, ring, n + 1, 1))
                driver = runs.get((st, dt, ring, n, 2))
                if not (a and more and driver) or a["pressed_min"] <= 0:
                    continue
                if max(a["idle_scoopie"], more["idle_scoopie"], driver["idle_scoopie"]) > 0.05:
                    continue
                gs, gd = more["sold_min"] - a["sold_min"], driver["sold_min"] - a["sold_min"]
                verdict = "second driver" if gd > gs else "Scoopie"
                if gd < 1.0:
                    verdict += " (driver is a trap: under 1 cube a minute)"
                print("| %s / %s | %d | %d Scoopies, 1 driver | %+.1f | %+.1f | %s |" % (MK[st], MK[dt], a["metres"], n, gs, gd, verdict))


if __name__ == "__main__":
    main()
