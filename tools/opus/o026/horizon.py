#!/usr/bin/env python3
"""O026: minutes saved by each Lumi upgrade over the current world plus two
return trips, from the [o026] step lines of tests/test_opus_026.gd (sweep).

Per loadout the probe gives sales (bale value before the depot's sell factor),
bonus (clean-block reward, Economy.hex_bonus, paid unmultiplied by
slice_orbit.gd:474), junk volume and seconds for one fixed workload. The depot
multiplies sales only: sf(n) = (bin + base bonus) * 3.5^n / 3.2.

  income/min(sf) = (sales*sf + bonus) * 60 / time_s
  clean/min      = volume * 60 / time_s
  cleaning minutes saved over H Lumi-minutes = H * (1 - clean0/clean1)
  money minutes saved over H                 = H * (1 - inc0/inc1)
  this world counts the larger of the two (Lumi's minutes serve both goals at once)
  minutes spent buying                        = price / inc0(sf of the wallet paid from)

Portable tools (all of these) help on every world, so a horizon is
H_cur (rest of this world) + 2 * R (two return trips). On a return trip
money is not the limit once a world has woken far hubs, so only cleaning
minutes count there (--return-money to count both).

usage: horizon.py LOG [--hcur 35] [--ret 30] [--n 0] [--scenario lanes_boost_60m]
"""
import json
import statistics
import sys


def trade(n):
    return 3.5 ** n / 3.2


def load(path):
    steps = []
    for line in open(path, encoding="utf-8", errors="replace"):
        if line.startswith("[o026] {"):
            d = json.loads(line[7:])
            if d["tag"] == "step":
                steps.append(d)
    return steps


def rates(m, sf):
    t = max(float(m["time_s"]), 0.001)
    return (float(m["sales"]) * sf + float(m["bonus"])) * 60.0 / t, float(m["volume"]) * 60.0 / t


def evaluate(steps, scenario, hcur, ret, n, return_money=False):
    sf = trade(n)
    out = []
    for s in steps:
        if s["scenario"] != scenario:
            continue
        inc0, cl0 = rates(s, sf)
        rows = []
        for o in s["offers"]:
            inc1, cl1 = rates(o, sf)
            f_clean = 1.0 - cl0 / cl1 if cl1 > 0 else 0.0
            f_inc = 1.0 - inc0 / inc1 if inc1 > 0 else 0.0
            hexes = int(o["hexes"]) - int(s["hexes"])
            saved_cur = hcur * max(f_clean, f_inc, 0.0)
            saved_ret = 2 * ret * (max(f_clean, f_inc, 0.0) if return_money else max(f_clean, 0.0))
            cost_min = float(o["cost"]) / max(inc0, 0.0001)
            rows.append({"id": o["id"], "level": o["level"], "cost": o["cost"], "cost_min": cost_min,
                         "f_clean": f_clean, "f_inc": f_inc, "hexes": hexes,
                         "saved_cur": saved_cur, "saved_ret": saved_ret,
                         "net": saved_cur + saved_ret - cost_min,
                         "defer": saved_cur < cost_min})
        # Pareto: another offer costs no more minutes and saves no fewer, one strictly.
        for a in rows:
            a["dom"] = ""
            tot_a = a["saved_cur"] + a["saved_ret"]
            if tot_a <= 1e-6:
                a["dom"] = "saves nothing"
                continue
            for b in rows:
                if b is a:
                    continue
                tot_b = b["saved_cur"] + b["saved_ret"]
                if b["cost_min"] <= a["cost_min"] and tot_b >= tot_a and (b["cost_min"] < a["cost_min"] or tot_b > tot_a):
                    a["dom"] = "%s %d" % (b["id"], b["level"])
                    break
        out.append({"step": s["step"], "pick": s["pick"], "pick_level": s["pick_level"], "inc": inc0, "clean": cl0,
                    "rows": rows, "levels": s["levels"]})
    return out


def summary(ev):
    by = {}
    for e in ev:
        for r in e["rows"]:
            b = by.setdefault(r["id"], {"offers": 0, "dom": 0, "net": [], "defer": 0, "f_clean": [], "f_inc": []})
            b["offers"] += 1
            b["dom"] += 1 if r["dom"] else 0
            b["defer"] += 1 if r["defer"] else 0
            b["net"].append(r["net"])
            b["f_clean"].append(r["f_clean"])
            b["f_inc"].append(r["f_inc"])
    return by


def main():
    a = sys.argv[1:]
    if not a:
        print(__doc__)
        return
    path = a[0]
    opt = {"--hcur": "35", "--ret": "30", "--n": "0", "--scenario": "lanes_boost_60m"}
    i = 1
    flags = set()
    while i < len(a):
        if a[i] in opt:
            opt[a[i]] = a[i + 1]
            i += 2
        else:
            flags.add(a[i])
            i += 1
    steps = load(path)
    if not steps:
        print("no [o026] step lines in", path)
        return
    hcur, ret, n = float(opt["--hcur"]), float(opt["--ret"]), int(opt["--n"])
    ev = evaluate(steps, opt["--scenario"], hcur, ret, n, "--return-money" in flags)
    print("## %s, sale factor %.4g (n=%d far hubs), H_cur %g min, two returns of %g min" % (opt["--scenario"], trade(n), n, hcur, ret))
    print()
    print("| # | loadout income/min | clean/min | pick | best net (min) | best-net offer | dominated offers |")
    print("|---:|---:|---:|---|---:|---|---:|")
    for e in ev:
        best = max(e["rows"], key=lambda r: r["net"]) if e["rows"] else None
        print("| %d | %.1f | %.1f | %s %s | %.1f | %s %d | %d of %d |" % (
            e["step"] + 1, e["inc"], e["clean"], e["pick"], e["pick_level"], best["net"] if best else 0,
            best["id"] if best else "", best["level"] if best else 0, sum(1 for r in e["rows"] if r["dom"]), len(e["rows"])))
    print()
    print("| upgrade | offers | dominated | buy-now loses to deferring | median cleaning saved % | median income gain % | median net min |")
    print("|---|---:|---:|---:|---:|---:|---:|")
    for k, b in sorted(summary(ev).items(), key=lambda kv: -statistics.median(kv[1]["net"])):
        print("| %s | %d | %d | %d | %.1f | %.1f | %.1f |" % (k, b["offers"], b["dom"], b["defer"],
              100 * statistics.median(b["f_clean"]), 100 * statistics.median(b["f_inc"]), statistics.median(b["net"])))
    if "--offers" in flags:
        for e in ev:
            print("\nstep", e["step"] + 1)
            for r in sorted(e["rows"], key=lambda r: -r["net"]):
                print("  %-20s %2d cost %8.0f = %7.1f min  clean %+6.1f%%  inc %+6.1f%%  hexes %+d  net %7.1f  %s%s" % (
                    r["id"], r["level"], r["cost"], r["cost_min"], 100 * r["f_clean"], 100 * r["f_inc"], r["hexes"],
                    r["net"], r["dom"], "  DEFER" if r["defer"] else ""))


if __name__ == "__main__":
    main()
