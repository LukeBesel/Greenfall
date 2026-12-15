#!/usr/bin/env python3
"""[F109] Tables from the sweep's JSON lines (tools/fable/f109/measure.gd).

    python3 tools/fable/f109/stats.py OUT_DIR [--json]

Every comparison is paired by seed: the same strip, blob, debris and random stream.
"""
import glob, json, os, statistics as st, sys

KEYS = ["block_s", "hauled_s", "clean_go_m", "haul_m", "bale_wait_mean", "bale_wait_max", "gap", "beside", "leapfrog", "idle_s"]


def load(d):
    rows = []
    for f in sorted(glob.glob(os.path.join(d, "*.jsonl"))):
        for line in open(f):
            if line.strip():
                rows.append(json.loads(line))
    return rows


def med(v):
    return st.median(v) if v else float("nan")


def p95(v):
    v = sorted(v)
    return v[min(len(v) - 1, int(round(0.95 * (len(v) - 1))))] if v else float("nan")


def main():
    d = sys.argv[1] if len(sys.argv) > 1 else "/tmp/f109"
    rows = load(d)
    by = {}
    for r in rows:
        by[(r["cleaners"], r["haulers"], r["tier"], r["seed"], r["shape"], r["policy"])] = r
    crews = sorted({(r["cleaners"], r["haulers"], r["tier"]) for r in rows})
    seeds = sorted({r["seed"] for r in rows})
    out = {"runs": len(rows), "seeds": len(seeds), "unfinished": sum(1 for r in rows if r["hauled_s"] < 0), "crews": []}
    for c in crews:
        e = {"crew": list(c), "cells": {}, "shape_cost": {}, "spread_gain": {}}
        for shape in ("serpentine", "compact"):
            for pol in ("head", "spread"):
                rs = [by[(*c, s, shape, pol)] for s in seeds if (*c, s, shape, pol) in by]
                e["cells"]["%s/%s" % (shape, pol)] = {k: round(med([r[k] for r in rs]), 3) for k in KEYS} | {"n": len(rs)}
        # serpentine against compact under the crew's own rule, per seed (percent)
        for k in ("block_s", "hauled_s", "clean_go_m", "haul_m", "bale_wait_mean"):
            v = [100.0 * (by[(*c, s, "serpentine", "head")][k] / by[(*c, s, "compact", "head")][k] - 1.0)
                 for s in seeds if (*c, s, "serpentine", "head") in by and by[(*c, s, "compact", "head")][k] > 0]
            e["shape_cost"][k] = [round(med(v), 1), round(p95(v), 1)]
        # spread against head on each shape, per seed (percent; negative = spread is lower)
        for shape in ("serpentine", "compact"):
            g = {}
            for k in ("block_s", "hauled_s", "clean_go_m", "haul_m", "bale_wait_mean", "bale_wait_max"):
                v = [100.0 * (by[(*c, s, shape, "spread")][k] / by[(*c, s, shape, "head")][k] - 1.0)
                     for s in seeds if (*c, s, shape, "spread") in by and by[(*c, s, shape, "head")][k] > 0]
                g[k] = [round(med(v), 1), round(min(v), 1), round(max(v), 1)]
            # seconds, not percent: the hauling the spread costs or saves
            dv = [by[(*c, s, shape, "spread")]["hauled_s"] - by[(*c, s, shape, "head")]["hauled_s"] for s in seeds if (*c, s, shape, "spread") in by]
            g["hauled_s_delta"] = [round(med(dv), 1), round(min(dv), 1), round(max(dv), 1)]
            dv = [(by[(*c, s, shape, "spread")]["hauled_s"] - by[(*c, s, shape, "spread")]["block_s"])
                  - (by[(*c, s, shape, "head")]["hauled_s"] - by[(*c, s, shape, "head")]["block_s"]) for s in seeds if (*c, s, shape, "spread") in by]
            g["haul_tail_s_delta"] = [round(med(dv), 1), round(min(dv), 1), round(max(dv), 1)]
            e["spread_gain"][shape] = g
        out["crews"].append(e)
    if "--json" in sys.argv:
        print(json.dumps(out))
        return 0
    print("[f109] %d runs, %d seeds, %d did not finish hauling in 4 h" % (out["runs"], out["seeds"], out["unfinished"]))
    print("[f109] medians per crew (cleaners, haulers, tier):")
    print("[f109] %-9s %-17s %8s %9s %10s %8s %9s %6s %7s %9s" % ("crew", "shape/policy", "block s", "hauled s", "clean m", "haul m", "bale wait", "gap", "beside", "leapfrog"))
    for e in out["crews"]:
        for name, c in e["cells"].items():
            print("[f109] %-9s %-17s %8.0f %9.0f %10.0f %8.0f %9.0f %6.2f %6.0f%% %8.0f%%" % (
                ",".join(map(str, e["crew"])), name, c["block_s"], c["hauled_s"], c["clean_go_m"], c["haul_m"],
                c["bale_wait_mean"], c["gap"], 100 * c["beside"], 100 * c["leapfrog"]))
    print("[f109] winding strip against blob, the crew's own rule, percent (median, p95):")
    for e in out["crews"]:
        print("[f109] %-9s %s" % (",".join(map(str, e["crew"])), "  ".join("%s %+.1f/%+.1f" % (k, v[0], v[1]) for k, v in e["shape_cost"].items())))
    print("[f109] spread against the crew's own rule (median, min, max): percent, then seconds")
    for e in out["crews"]:
        for shape, g in e["spread_gain"].items():
            print("[f109] %-9s %-10s %s" % (",".join(map(str, e["crew"])), shape, "  ".join("%s %+.1f(%+.1f..%+.1f)" % (k, *v) for k, v in g.items())))
    return 0


if __name__ == "__main__":
    sys.exit(main())
