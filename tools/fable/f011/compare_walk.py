#!/usr/bin/env python3
"""F011: model error of the opening simulation against a real-input walk.

    python3 tools/fable/f011/compare_walk.py WALK_LOG SWEEP_LOG POLICY [SEED]

WALK_LOG is the output of
    godot --headless --path . -- --fresh --orbit --no-intro --walk-opening \
        --walk-opening-full --walk-opening-direct --walk-opening-rhythm \
        --walk-opening-reaction-ms=320 --time-scale=4 --save-dir=NAME
(every price earned with real keys). SWEEP_LOG holds the [f011] lines of
tests/test_fable_011.gd. Prints the game minutes at each shared checkpoint
and the relative error at the first hire.
"""
import json
import re
import sys

STEPS = [("baler", "baler"), ("power", "power"), ("tower", "tower"), ("glim", "juno"), ("bench2", "bay"), ("robot", "hire")]


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    walk = {}
    grades = ""
    for line in open(sys.argv[1], encoding="utf-8", errors="replace"):
        m = re.match(r"\[walk-opening\] time: (\w+) took [\d.]+ game min \(([\d.]+) min in all\)", line)
        if m:
            walk[m.group(1)] = float(m.group(2))
        if line.startswith("[walk-opening] grades"):
            grades = line.strip()
    seed = int(sys.argv[4]) if len(sys.argv) > 4 else 4471
    sim = None
    for line in open(sys.argv[2], encoding="utf-8", errors="replace"):
        if line.startswith("[f011] {"):
            d = json.loads(line[7:])
            if d["policy"] == sys.argv[3] and d["seed"] == seed:
                sim = d
    if sim is None or "robot" not in walk:
        sys.exit("missing the policy line or the walk's robot step")
    print("| Checkpoint | Real walk (min) | Simulation (min) | Difference |")
    print("|---|---:|---:|---:|")
    for real, mine in STEPS:
        if real in walk:
            print("| %s | %.1f | %.2f | %+.2f |" % (mine, walk[real], sim[mine + "_min"], sim[mine + "_min"] - walk[real]))
    print("first hire error: %+.1f%%" % (100.0 * (sim["hire_min"] - walk["robot"]) / walk["robot"]))
    print("simulated presses:", sim["presses"])
    print(grades)


if __name__ == "__main__":
    main()
