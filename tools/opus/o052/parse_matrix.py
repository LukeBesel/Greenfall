#!/usr/bin/env python3
"""O052: summarise load_matrix.sh logs: median / worst per planet and cache state.
Usage: python3 -I tools/opus/o052/parse_matrix.py <logdir>"""
import json, re, statistics, sys, pathlib, collections
rows = collections.defaultdict(list)
for f in sorted(pathlib.Path(sys.argv[1]).glob("*.log")):
    planet, state, rep = f.stem.split("_")
    t = f.read_text(errors="replace")
    m = re.search(r"\[orbit-load\] (\{.*?\}) streamer=(\{.*?\}) chunks", t)
    if not m:
        print("no load line:", f.name); continue
    g, s = json.loads(m.group(1)), json.loads(m.group(2))
    reach = [int(x) for x in re.findall(r"\[sites\] hub \d+ reach fix: (\d+) ms", t)]
    site = re.search(r"\[orbit-load\] start site (\d+) ms", t)
    live = re.search(r"first live frames: (\d+) ms, (\d+) ms", t)
    rows[(planet, state)].append({
        "build": g["build_ms"], "grid_load": g["grid_load_ms"], "planet(survey+geo)": g["planet_ms"],
        "shell": s.get("shell_ms", 0), "streamer_setup": g.get("streamer_setup_ms", 0), "settle": g.get("settle_ms", 0),
        "chunk_build_sum": s["build_us_sum"] / 1000, "chunk_build_max": s["build_us_max"] / 1000,
        "chunk_apply_sum": s["apply_us_sum"] / 1000, "chunk_apply_max": s["apply_us_max"] / 1000,
        "chunks": s["built"], "collide": s["collide"],
        "reach_fix_hub0": reach[0] if reach else -1, "start_site": int(site.group(1)) if site else -1,
        "site_patch_hud": g.get("site_patch_hud_ms", 0), "junk_fill": g.get("junk_fill_ms", 0),
    })
keys = list(next(iter(rows.values()))[0].keys())
print("| planet | state | n | " + " | ".join(keys) + " |")
print("|" + "---|" * (len(keys) + 3))
for (p, st), rs in sorted(rows.items()):
    cells = []
    for k in keys:
        v = [r[k] for r in rs]
        cells.append(f"{statistics.median(v):.0f}/{max(v):.0f}")
    print(f"| {p} | {st} | {len(rs)} | " + " | ".join(cells) + " |")
