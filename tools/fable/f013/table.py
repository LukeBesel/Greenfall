#!/usr/bin/env python3
"""F013: the [f013] lines of a tests/test_fable_013.gd run as tables.

    python3 tools/fable/f013/table.py LOG
"""
import json
import sys


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    rows, static = {}, []
    for line in open(sys.argv[1], encoding="utf-8", errors="replace"):
        if line.startswith("[f013] {"):
            d = json.loads(line[7:])
            rows.setdefault(d["policy"], []).append(d)
        elif line.startswith("[f013] static"):
            static.append(line[7:].strip())

    def span(items, key, fmt="%.0f"):
        lo, hi = min(x[key] for x in items), max(x[key] for x in items)
        return fmt % lo if fmt % lo == fmt % hi else (fmt % lo) + " to " + (fmt % hi)

    print("| Arm | Cubes earned | Wallet gain | Parts gain | Lumi's loads | Walks for crew bales | Hexes cleaned | Bales left waiting | Driver idle (min) |")
    print("|---|---:|---:|---:|---:|---:|---:|---:|---:|")
    for name, items in rows.items():
        items = [x for x in items if x["seed"] in (4471, 7, 90210)][:3]
        print("| %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (
            name, span(items, "earned"), span(items, "wallet_gain"), span(items, "parts_gain"), span(items, "lumi_loads"),
            span(items, "haul_trips"), span(items, "clean"), span(items, "waiting"), span(items, "idle_driver_min", "%.1f")))
    print()
    for line in static:
        print("- " + line)


if __name__ == "__main__":
    main()
