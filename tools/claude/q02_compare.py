#!/usr/bin/env python3
"""Q02: side-by-side numbers from autoplay runs with --autoplay-spend=plan|free|useful.

usage: python3 tools/claude/q02_compare.py RUN [RUN...]
  RUN = a name like plan_1: reads docs/qa/claude/q02_logs/RUN.json (a kept copy) or else
        screenshots/autoplay_report_q02_RUN.json, and docs/qa/claude/q02_logs/RUN.log (the [card]
        lines). Prints Markdown tables.
"""
import json
import re
import sys

MARKS = [("first upgrade", "first_upgrade_s"), ("Baler", "baler_s"), ("first bale sold", "first_cashin_s"),
         ("first hex", "first_hex_s"), ("Glim repaired", "glim_repair_s"), ("Bot Bay", "@bench_tier"),
         ("first robot (Scoopie)", "first_robot_s"), ("first Haul Bug", "first_haulbug_s"), ("base 2", "base_2_s")]
SAMPLE_AT = [5, 10, 15, 20, 30, 45]
CARD_RE = re.compile(r'^\[card\] ([0-9.]+) min  (\S+)  "([^"]*)"')


def load(run):
    try:
        r = json.load(open(f"docs/qa/claude/q02_logs/{run}.json"))
    except FileNotFoundError:
        r = json.load(open(f"screenshots/autoplay_report_q02_{run}.json"))
    cards = []
    try:
        for line in open(f"docs/qa/claude/q02_logs/{run}.log", errors="replace"):
            m = CARD_RE.match(line)
            if m:
                cards.append((float(m.group(1)), m.group(2), m.group(3)))
    except FileNotFoundError:
        pass
    return r, cards


def mark(r, key):
    if key.startswith("@"):
        for e in r.get("timeline", []):
            if e.get("kind") == key[1:]:
                return e["t"] / 60.0
        return None
    return r[key] / 60.0 if key in r else None


def fmt(v, nd=1):
    if v is None:
        return "never"
    return f"{v:.{nd}f}"


def sample_near(q, t):
    best = None
    for s in q["samples"]:
        if s["tag"] == "" and s["t_min"] <= t + 0.6:
            best = s
    return best


def card_spans(cards, end):
    out = []
    for i, (t, cid, text) in enumerate(cards):
        t2 = cards[i + 1][0] if i + 1 < len(cards) else end
        out.append((t2 - t, cid, text, t))
    return out


def main(runs):
    data = {run: load(run) for run in runs}
    print("| milestone (game min) | " + " | ".join(runs) + " |")
    print("|---|" + "---|" * len(runs))
    for label, key in MARKS:
        print(f"| {label} | " + " | ".join(fmt(mark(data[r][0], key)) for r in runs) + " |")
    print()
    print("| at the 2nd bale sold | " + " | ".join(runs) + " |")
    print("|---|" + "---|" * len(runs))
    for label, key in [("cubes in purse", "pace_cubes_at_2nd_bale"), ("upgrades already bought", "pace_upgrades_at_2nd_bale"),
                       ("upgrades affordable", "pace_affordable_at_2nd_bale")]:
        print(f"| {label} | " + " | ".join(fmt(data[r][0].get(key), 0) for r in runs) + " |")
    print()
    print("Two-bale purchasing power (bale = mean of the last 3 sold; 2B = two bales; costs in bales):")
    print()
    print("| min | " + " | ".join(runs) + " |")
    print("|---|" + "---|" * len(runs))
    for t in SAMPLE_AT:
        cells = []
        for r in runs:
            s = sample_near(data[r][0]["q02"], t)
            if s is None or s["bale"] <= 0:
                cells.append("no bale yet")
                continue
            cells.append(f"bale {s['bale']:.0f}, {s['upg_le_2bales']} upg <= 2B, cheapest {s['cheapest_upg_bales']:.1f}B, "
                         f"Scoopie {s['scoopie_bales']:.1f}B, card {s['card_bales']:.1f}B ({s['card']}), purse {s['cubes']:.0f}")
        print(f"| {t} | " + " | ".join(cells) + " |")
    print()
    print("| idle and end state | " + " | ".join(runs) + " |")
    print("|---|" + "---|" * len(runs))
    rows = []
    for r in runs:
        rep, cards = data[r]
        end = rep["game_time_min"]
        gg = rep["goal_gaps_min"]
        dg = rep["dead_gaps_min"]
        spans = sorted(card_spans(cards, end), reverse=True)
        rows.append({
            "gaps > 3 min with no goal (count / total min)": f"{len(gg)} / {sum(g[2] for g in gg):.1f}",
            "longest no-goal gap": (f"{max(g[2] for g in gg):.1f} ({max(gg, key=lambda g: g[2])[0]}-{max(gg, key=lambda g: g[2])[1]})" if gg else "none"),
            "gaps > 3 min with no goal and no purchase (count / total min)": f"{len(dg)} / {sum(g[2] for g in dg):.1f}",
            "longest card step": (f"{spans[0][0]:.1f} min '{spans[0][2]}' from {spans[0][3]:.1f}" if spans else "?"),
            "card steps up 5+ min": str(sum(1 for s in spans if s[0] >= 5.0)),
            "goals done": str(rep.get("goals_done")),
            "hexes cleaned": str(rep["hexes_cleaned"]),
            "base level": str(rep["hub_level"]),
            "cubes earned": f"{rep['earned_total']:.0f}",
            "bales sold": str(rep["q02"]["bales_sold"]),
            "upgrade levels bought": str(sum(rep["upgrades"].values())),
            "free-pass buys / cubes": f"{len(rep['q02']['free_buys'])} / {rep['q02']['free_spent']:.0f}",
            "run length (game min)": f"{end:.1f}",
        })
    for k in rows[0]:
        print(f"| {k} | " + " | ".join(row[k] for row in rows) + " |")


if __name__ == "__main__":
    main(sys.argv[1:])
