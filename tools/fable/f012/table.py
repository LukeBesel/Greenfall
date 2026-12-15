#!/usr/bin/env python3
"""F012: the [f012] lines of a tests/test_fable_012.gd run as a table.

    python3 tools/fable/f012/table.py LOG

Game minutes to each purchase of the West Bank, the crew at the bridge, what
was left in the wallet, and the longest stretch without a purchase.
"""
import json
import sys


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    print("| Seed | Player | First hire | Driver | Workshop | Bridge | Robots | Cubes left | Parts left | Longest wait for a purchase |")
    print("|---:|---|---:|---:|---:|---:|---:|---:|---:|---|")
    for line in open(sys.argv[1], encoding="utf-8", errors="replace"):
        if not line.startswith("[f012] {"):
            continue
        d = json.loads(line[7:])
        gap = d["gap_no_purchase"]
        print("| %d | %s | %.1f | %.1f | %.1f | %.1f | %d | %d | %d | %.1f min from %.0f min, %s |" % (
            d["seed"], d["policy"], d["hire_min"], d["haulbug_min"], d["base2_min"], d["west_min"],
            d["robots"], d["cubes"], d["parts"], gap[0] / 60.0, gap[1], gap[2]))


if __name__ == "__main__":
    main()
