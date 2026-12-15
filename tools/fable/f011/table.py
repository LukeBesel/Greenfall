#!/usr/bin/env python3
"""F011: turn the [f011] lines of a tests/test_fable_011.gd run into a table.

    python3 tools/fable/f011/table.py LOG [--seeds]

One row per policy: the range over the world seeds of the minutes to the
Bot Bay and to the first Scoopie and of the seconds between them, then the
presses (Perfect / early / late / late and penalized) summed over the seeds.
--seeds prints a row per seed instead.
"""
import json
import sys


def rows(path):
    seen = set()
    for line in open(path, encoding="utf-8", errors="replace"):
        if line.startswith("[f011] {"):
            d = json.loads(line[7:])
            key = (d["policy"], d["seed"])
            if key not in seen:
                seen.add(key)
                yield d


def span(values, fmt):
    lo, hi = min(values), max(values)
    return fmt % lo if abs(hi - lo) < 0.005 else (fmt + " to " + fmt) % (lo, hi)


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    data = list(rows(sys.argv[1]))
    if "--seeds" in sys.argv:
        print("| Policy | Seed | Bay min | Hire min | Wait s | Loads | Cubes left | Parts left |")
        print("|---|---:|---:|---:|---:|---:|---:|---:|")
        for d in data:
            print("| %s | %d | %.2f | %.2f | %.0f | %d | %.0f | %d |" % (
                d["policy"], d["seed"], d["bay_min"], d["hire_min"], d["stall_s"], d["loads"], d["cubes"], d["parts"]))
        return
    order = []
    by = {}
    for d in data:
        if d["policy"] not in by:
            order.append(d["policy"])
        by.setdefault(d["policy"], []).append(d)
    print("| Policy | Bot Bay (min) | First Scoopie (min) | Wait after the Bay (s) | Perfect / early / late / penalized | Optional buys |")
    print("|---|---:|---:|---:|---:|---:|")
    for name in order:
        runs = by[name]
        press = [sum(r["presses"][k] for r in runs) for k in ("perfect", "early", "late_ok", "late_penalized")]
        print("| %s | %s | %s | %s | %d / %d / %d / %d | %s |" % (
            name, span([r["bay_min"] for r in runs], "%.1f"), span([r["hire_min"] for r in runs], "%.1f"),
            span([r["stall_s"] for r in runs], "%.0f"), press[0], press[1], press[2], press[3],
            span([len(r["optional"]) for r in runs], "%d")))


if __name__ == "__main__":
    main()
