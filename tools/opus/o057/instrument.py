#!/usr/bin/env python3
"""O057: add one ScanMeter.hit() line at the top of metered functions in a DISPOSABLE copy.
usage: python3 instrument.py /path/to/disposable/copy"""
import re, sys
root = sys.argv[1]
M = 'preload("res://tools/opus/o057/scan_meter.gd").hit("%s")'
targets = {
    "planet/sites/site_manager.gd": ["planet_counts", "region_counts", "grow", "region_at"],
    "planet/sphere/sphere_cells.gd": ["clean_fraction", "_write_all"],
    "planet/planet_data.gd": ["recount"],
    "planet/cd_finds.gd": ["on_hex_cleaned"],
    "systems/tunes.gd": ["cds_left", "available"],
    "story/treasures.gd": ["cds"],
    "planet/bellford/bellford.gd": ["_measure_bank"],
    "systems/fable/f051/signal_mask.gd": ["_build"],
}
for rel, funcs in targets.items():
    p = f"{root}/{rel}"
    src = open(p).read().split("\n")
    out = []
    i = 0
    done = set()
    while i < len(src):
        line = src[i]
        out.append(line)
        m = re.match(r'^(static )?func (\w+)\(', line)
        if m and m.group(2) in funcs:
            # find end of signature (line ending with ':')
            while not out[-1].rstrip().endswith(":"):
                i += 1
                out.append(src[i])
            out.append("\t" + M % m.group(2))
            done.add(m.group(2))
        i += 1
    open(p, "w").write("\n".join(out))
    missing = set(funcs) - done
    print(rel, "metered", sorted(done), "MISSING" if missing else "", sorted(missing) if missing else "")
# live_counts recount branch
p = f"{root}/planet/sites/site_manager.gd"
s = open(p).read()
s = s.replace("\t\t_survey_result = planet_counts()\n", "\t\t" + M % "live_counts_recount" + "\n\t\t_survey_result = planet_counts()\n", 1)
open(p, "w").write(s)
