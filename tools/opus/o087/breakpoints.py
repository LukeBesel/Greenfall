#!/usr/bin/env python3
"""O087: hover-sled breakpoints from the production motor timings.

Input: the `[o087]` lines printed by tests/test_opus_087.gd (stop-to-stop travel on the real
SphereMotor with the real HoverSled.mount() tuning, production Economy prices) and the measured
dense-street chest fill rates from tools/opus/o087/sweep.sh (real game, feel_probe --feel=sweep).

usage: python3 -I breakpoints.py /tmp/o087_test.log
Prints markdown tables. Everything not read from the log is a named model constant below.
"""
import json
import math
import re
import sys

CUBE_TIME = 1.7      # player/patch.gd CUBE_TIME: one press
BITE = 1.22          # SphereField.FLAT_BITE_VOL (printed by the sweep probe)
PIECE_VOL = 2.0      # mean piece volume of the measured lane (62.2 / 31)
# Handling per bale (E to pick up). Walking: one press. Riding: E always dismounts first
# (player/vehicle.gd _unhandled_input swallows it), so dismount + pick up + remount.
HANDLE_WALK = 0.5
HANDLE_SLED = 1.5
SCALE_WALK = 1.0     # put the stack on the scale
SCALE_SLED = 2.0     # dismount, deliver, walk back 1.6 m, remount


def load(path):
    stop, cost, dists = {}, {}, None
    for line in open(path, encoding="utf-8", errors="replace"):
        m = re.match(r"\[o087\] stop tread=(\d+) (\S+) (\[.*?\]) over", line)
        if m:
            stop[(int(m.group(1)), m.group(2))] = json.loads(m.group(3))
        m = re.match(r"\[o087\] cost (\S+) (\[.*\])", line)
        if m:
            cost[m.group(1)] = json.loads(m.group(2))
        m = re.match(r"\[o087\] dists (\[.*\])", line)
        if m:
            dists = json.loads(m.group(1))
    return stop, cost, dists


def interp(dists, ts, d):
    """Log-log interpolation of the measured stop-to-stop time; linear beyond the last point."""
    if d <= dists[0]:
        return ts[0] * d / dists[0]
    for i in range(1, len(dists)):
        if d <= dists[i]:
            a, b = math.log(dists[i - 1]), math.log(dists[i])
            f = (math.log(d) - a) / (b - a)
            return math.exp(math.log(ts[i - 1]) + f * (math.log(ts[i]) - math.log(ts[i - 1])))
    slope = (ts[-1] - ts[-2]) / (dists[-1] - dists[-2])
    return ts[-1] + slope * (d - dists[-1])


def best_travel(stop, dists, tread, sled, d):
    """Fastest stop-to-stop time over d with what the profile owns (boost or not, ride or walk).
    Returns (seconds, mode)."""
    opts = [("walk", stop[(tread, "walk")]), ("walk+boost", stop[(tread, "walk+boost")])]
    if sled > 0:
        opts += [("sled%d" % sled, stop[(tread, "sled%d" % sled)]),
                 ("sled%d+boost" % sled, stop[(tread, "sled%d+boost" % sled)])]
    return min((interp(dists, ts, d), name) for name, ts in opts)


def trip(stop, dists, p, route):
    """Seconds and volume for one scale trip: fill S chests, press, carry the stack home."""
    S = p["carry"]
    C = 12 + 5 * p["chest"]
    out, mode_out = best_travel(stop, dists, p["tread"], p["sled"], route["bin_m"])
    riding = mode_out.startswith("sled")
    if route["kind"] == "dense":
        fill = route["fill"][("sled%d" % p["sled"]) if p["sled"] else "walk"]
        collect = S * C / fill
        collect_mode = "measured fill %.1f/s" % fill
    else:
        n = S * C / PIECE_VOL
        hop, hop_mode = best_travel(stop, dists, p["tread"], p["sled"], route["gap_m"])
        r = 3.0 * (1 + 0.4 * p["scoop"])
        k = 1 + p["locks"]
        bites = math.ceil(PIECE_VOL / BITE)
        collect = n * (hop + max(1, bites / k) / r)
        riding = riding or hop_mode.startswith("sled")
        collect_mode = "hop %s %.1fs" % (hop_mode, hop)
    handle = S * (CUBE_TIME + (HANDLE_SLED if riding else HANDLE_WALK)) + (SCALE_SLED if riding else SCALE_WALK)
    t = 2 * out + collect + handle
    return t, S * C, mode_out, collect_mode


def rate(stop, dists, p, route):
    t, v, *_ = trip(stop, dists, p, route)
    return v / t * 60.0  # volume per minute


UP = {"tread": "tread_speed", "chest": "compartment_size", "scoop": "scoop_speed",
      "locks": "multi_lock", "sled": "hover_sled"}


def next_cost(cost, p, key):
    if key == "carry":
        lv = p["carry"] - 1
        return 8.0 if lv == 0 else 120 * 1.9 ** lv
    row = cost[UP[key]]
    lv = p[key]
    return row[lv] if lv < len(row) else None


def main():
    stop, cost, dists = load(sys.argv[1])
    treads = sorted({t for t, _ in stop})
    # Measured dense-street fill (volume/s), sweep.sh: pulse-bound = base scoop, pace-bound = upgraded.
    fills = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}
    W = 10000.0  # volume to clear (about 5000 pieces)

    profiles = {
        "mid (Ochre-ish)": {"tread": 5, "chest": 10, "scoop": 5, "locks": 2, "carry": 3, "sled": 0},
        "late": {"tread": 10, "chest": 20, "scoop": 8, "locks": 3, "carry": 5, "sled": 0},
    }
    routes = []
    for b in [25, 50, 100, 200, 400]:
        routes.append({"name": "dense street, scale %d m" % b, "kind": "dense", "bin_m": b, "fill": fills.get("late", {})})
    for g in [15, 40, 100]:
        for b in [300, 800, 1700]:
            routes.append({"name": "sparse, %d m between pieces, scale %d m" % (g, b), "kind": "sparse", "gap_m": g, "bin_m": b})

    print("## Point-to-point (stop to stop) on the production motor, seconds\n")
    print("| tread | mode | " + " | ".join("%g m" % d for d in dists) + " |")
    print("|---|---|" + "---|" * len(dists))
    for (t, name), ts in sorted(stop.items()):
        print("| %d | %s | %s |" % (t, name, " | ".join("%.2f" % x for x in ts)))

    print("\n## Crossover: shortest stop-to-stop hop where the boosted sled beats boosted walking\n")
    print("| tread | sled1 | sled2 | sled3 |")
    print("|---|---|---|---|")
    for t in treads:
        cells = []
        for s in (1, 2, 3):
            x = None
            for d in range(5, 1701, 5):
                if interp(dists, stop[(t, "sled%d+boost" % s)], d) < interp(dists, stop[(t, "walk+boost")], d):
                    x = d
                    break
            cells.append("%s m" % x if x else "never")
        print("| %d | %s |" % (t, " | ".join(cells)))

    for pname, p0 in profiles.items():
        if p0["tread"] not in treads or p0["tread"] + 1 not in treads:
            continue
        print("\n## %s profile %s: next purchase, minutes saved clearing %d volume per 1000 cubes\n" % (pname, json.dumps(p0), W))
        print("| route | base vol/min | tread +1 | chest +1 | scoop +1 | locks +1 | carry +1 | sled T1 | best | sled T1 vs walk |")
        print("|---|---|---|---|---|---|---|---|---|---|")
        for rt in routes:
            if rt["kind"] == "dense" and not rt["fill"]:
                continue
            if rt["kind"] == "dense" and p0["tread"] != 10:
                continue  # dense fill only measured on the late upgrade set
            base = rate(stop, dists, p0, rt)
            row = []
            best = (-1, "")
            for key in ["tread", "chest", "scoop", "locks", "carry", "sled"]:
                p = dict(p0)
                p[key] += 1
                c = next_cost(cost, p0, key)
                if c is None or (rt["kind"] == "dense" and key in ("scoop", "locks", "tread")):
                    row.append("n/a")
                    continue
                if key == "sled" and rt["kind"] == "dense" and "sled1" not in rt["fill"]:
                    row.append("n/a")
                    continue
                r1 = rate(stop, dists, p, rt)
                saved = W / base - W / r1
                per = saved / c * 1000.0
                row.append("%.2f (%.0f c)" % (per, c))
                if per > best[0]:
                    best = (per, key)
            p = dict(p0)
            p["sled"] = 1
            r_s = rate(stop, dists, p, rt) if (rt["kind"] != "dense" or "sled1" in rt["fill"]) else 0
            print("| %s | %.1f | %s | %s | x%.2f |" % (rt["name"], base, " | ".join(row), best[1], r_s / base if r_s else 0))

    # Dense streets, late kit: throughput by sled tier with the measured fills, and seconds saved per
    # 1000 cubes for each tier step (the alternatives' fills were not measured on this kit).
    fl = fills.get("late", {})
    if fl:
        print("\n## Dense street, late kit: vol/min by sled tier (measured fills %s) and minutes saved clearing %d volume per 1000 cubes of the tier step\n" % (json.dumps(fl), W))
        print("| scale | walk | sled1 | sled2 | sled3 | T1 step | T2 step | T3 step |")
        print("|---|---|---|---|---|---|---|---|")
        for b in [25, 50, 100, 200, 400]:
            rt = {"kind": "dense", "bin_m": b, "fill": fl}
            rs = []
            for s_ in range(4):
                p = dict(profiles["late"])
                p["sled"] = s_
                rs.append(rate(stop, dists, p, rt) if (s_ == 0 or "sled%d" % s_ in fl) else None)
            steps = []
            for s_ in (1, 2, 3):
                if rs[s_] is None or rs[s_ - 1] is None:
                    steps.append("n/a")
                    continue
                c = cost["hover_sled"][s_ - 1]
                steps.append("%.2f (%.0f c)" % ((W / rs[s_ - 1] - W / rs[s_]) / c * 1000.0, c))
            print("| %d m | %s | %s |" % (b, " | ".join("%.1f" % r if r else "n/a" for r in rs), " | ".join(steps)))

    # Equal-budget: best spend of B cubes with vs without the sled (greedy by minutes saved per cube).
    print("\n## Equal budget from the late profile: greedy best spend with and without the sled\n")
    print("| route | budget | without sled: vol/min (buys) | with sled allowed: vol/min (buys) | sled share of eclipse |")
    print("|---|---|---|---|---|")
    for rt in routes:
        if rt["kind"] == "dense":
            continue
        for B in [10000, 25000, 115000]:
            res = []
            for allow in (False, True):
                p = dict(profiles["late"])
                left = B
                buys = {}
                while True:
                    base = rate(stop, dists, p, rt)
                    best = None
                    for key in ["tread", "chest", "scoop", "locks", "carry"] + (["sled"] if allow else []):
                        c = next_cost(cost, p, key)
                        if c is None or c > left or (key == "tread" and p["tread"] + 1 not in treads):
                            continue
                        if key == "sled" and p["sled"] >= 3:
                            continue
                        q = dict(p)
                        q[key] += 1
                        gain = (W / base - W / rate(stop, dists, q, rt)) / c
                        if best is None or gain > best[0]:
                            best = (gain, key, c)
                    if best is None or best[0] <= 0:
                        break
                    p[best[1]] += 1
                    left -= best[2]
                    buys[best[1]] = buys.get(best[1], 0) + 1
                res.append((rate(stop, dists, p, rt), buys))
            print("| %s | %d | %.1f %s | %.1f %s | %s |" % (rt["name"], B, res[0][0], json.dumps(res[0][1]), res[1][0], json.dumps(res[1][1]),
                  "sled bought, x%.2f" % (res[1][0] / res[0][0]) if res[1][1].get("sled") else "sled not chosen"))


if __name__ == "__main__":
    main()
