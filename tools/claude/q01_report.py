#!/usr/bin/env python3
"""Q01 (issue #98): tables from tools/claude/q01_watch.gd reports.

  python3 tools/claude/q01_report.py docs/qa/claude/q01_logs/run1.json [run2.json ...]

Prints, per run: the milestone timeline, every card step that stayed up over 60 s, every gap over
60 s between progress events, stretches where Lumi stood (moved < 5 m and picked up nothing per
10 s sample) for 60 s or more, sales by source per 10 minutes, and the choice points (samples
with two or more things the workbench would sell right now, and when each first became payable).
"""
import json
import sys

MILESTONES = [
    ("pickup", "first piece picked up by hand"),
    ("bin_dump", "first chest emptied in the bin (first pay)"),
    ("upgrade", "first upgrade bought"),
    ("bale_made", "first bale pressed (Baler)"),
    ("sale", "first bale sold at the scale"),
    ("hex", "first hex cleaned"),
    ("robot_scoopie", "first Scoopie built"),
    ("sale_crew_bale", "first crew bale sold (carried to the scale)"),
    ("robot_haulbug", "first Haul Bug built"),
    ("crew_sale", "first sale by the crew (Haul Bug)"),
]

# What each card step asks of the player (data/objectives.json): money = saving up for a price,
# wait = a timer / plans arriving, do = an action.
CARD_KIND = {
    "dump3": "do", "compartment": "money", "baler": "money", "power": "do", "tower": "money",
    "glim": "money", "hex": "do", "bench2": "money", "robot": "money", "hex3": "do", "robot2": "money",
    "hex10": "do", "haul": "wait+money", "base2": "money", "hub_fly_2": "do", "hub_wake_2": "do+money",
    "shuttle": "money", "hub_fly_3": "do", "hub_wake_3": "do+money", "tower2": "money",
    "research1": "wait", "hex20": "do", "rocket_tier_2": "money", "base3": "money",
}


def mm(s):
    return "%5.1f" % (float(s) / 60.0)


def report(path):
    r = json.load(open(path))
    end = float(r.get("now_s", 0))
    print("=" * 78)
    print("%s  (%.1f game min)" % (path, end / 60.0))
    f = r["firsts"]
    print("\nMilestones (game min):")
    for k, label in MILESTONES:
        v = f.get(k)
        print("  %-48s %s" % (label, mm(v["t_s"]) if v else "  never"))

    print("\nCard steps (start, minutes up, kind):")
    cards = r["cards"]
    for i, c in enumerate(cards):
        key, text, t0, dur = c[0], c[1], float(c[2]), float(c[3])
        if dur < 0:
            dur = end - t0
        kind = CARD_KIND.get(key, "?")
        flag = "  <-- over 60 s" if dur > 60 else ""
        print("  %s  %5.1f  %-12s %-13s %s%s" % (mm(t0), dur / 60.0, kind, key, text, flag))

    # Progress events: anything that changes what the player has or is asked.
    prog = []
    for e in r["events"]:
        if e["kind"] in ("upgrade", "robot", "hex", "research_done", "milestone"):
            prog.append((float(e["t_s"]), e["kind"] + ":" + str(e.get("id", e.get("type", e.get("hex", ""))))))
    for c in cards:
        prog.append((float(c[2]), "card:" + c[0]))
    prog.sort()
    print("\nGaps over 60 s with no progress event (upgrade, robot, hex, research, card change):")
    last = (0.0, "start")
    tot = 0.0
    for t, what in prog + [(end, "end")]:
        if t - last[0] > 60:
            tot += t - last[0]
            print("  %s -> %s  %4.1f min  after %s, until %s" % (mm(last[0]), mm(t), (t - last[0]) / 60.0, last[1], what))
        last = (t, what)
    print("  total %.1f min" % (tot / 60.0))

    print("\nLumi standing (moved < 5 m and no pickup per 10 s sample) for 60 s or more:")
    run = []
    for s in r["samples"] + [{"t_s": end, "moved_m": 99, "scoops": 1}]:
        if float(s["moved_m"]) < 5 and int(s["scoops"]) == 0:
            run.append(s)
        else:
            if len(run) >= 6:
                print("  %s -> %s  card %s" % (mm(run[0]["t_s"]), mm(run[-1]["t_s"]), run[0]["card"]))
            run = []

    print("\nSales by source, per 10 game min:")
    bins = {}
    for t, v, src in r["sales"]:
        b = int(float(t) // 600)
        bins.setdefault(b, {}).setdefault(src, [0, 0.0])
        bins[b][src][0] += 1
        bins[b][src][1] += float(v)
    for b in sorted(bins):
        print("  %2d-%2d min: %s" % (b * 10, b * 10 + 10, ", ".join("%s %d (%.0f c)" % (k, n, v) for k, (n, v) in sorted(bins[b].items()))))

    print("\nChoice points (the workbench sells two or more things the purse covers):")
    first_ready = {}
    n2 = 0
    n_any = 0
    for s in r["samples"]:
        ready = s.get("ready", [])
        if ready:
            n_any += 1
        if len(ready) >= 2:
            n2 += 1
        for it in ready:
            first_ready.setdefault(it, float(s["t_s"]))
    print("  samples with >=1 payable: %d of %d, with >=2: %d" % (n_any, len(r["samples"]), n2))
    for it, t in sorted(first_ready.items(), key=lambda x: x[1]):
        print("  %s  first payable: %s" % (mm(t), it))
    print("\nPurchases:")
    for e in r["events"]:
        if e["kind"] in ("upgrade", "robot", "research_done"):
            print("  %s  %s %s %s" % (mm(e["t_s"]), e["kind"], e.get("id", e.get("type", "")), e.get("level", "")))


def table(paths):
    rs = [(p.split("/")[-1].replace(".json", ""), json.load(open(p))) for p in paths]
    print("\n| milestone (game min) | " + " | ".join(n for n, _ in rs) + " |")
    print("|---|" + "---|" * len(rs))
    for k, label in MILESTONES:
        row = []
        for _, r in rs:
            v = r["firsts"].get(k)
            row.append("%.1f" % (float(v["t_s"]) / 60.0) if v else "never")
        print("| %s | %s |" % (label, " | ".join(row)))
    keys = []
    for _, r in rs:
        for c in r["cards"]:
            if c[0] and c[0] not in keys:
                keys.append(c[0])
    print("\n| card step: minutes up | " + " | ".join(n for n, _ in rs) + " |")
    print("|---|" + "---|" * len(rs))
    for k in keys:
        row = []
        for _, r in rs:
            end = float(r.get("now_s", 0))
            hit = [c for c in r["cards"] if c[0] == k]
            if not hit:
                row.append("-")
                continue
            t0 = float(hit[0][2])
            t1 = float(hit[-1][2]) + (float(hit[-1][3]) if float(hit[-1][3]) >= 0 else end - float(hit[-1][2]))
            row.append("%.1f (from %.1f)" % ((t1 - t0) / 60.0, t0 / 60.0))
        print("| %s %s | %s |" % (k, CARD_KIND.get(k, ""), " | ".join(row)))


if __name__ == "__main__":
    for p in sys.argv[1:]:
        report(p)
    if len(sys.argv) > 2:
        table(sys.argv[1:])
