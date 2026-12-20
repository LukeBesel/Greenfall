#!/usr/bin/env python3
"""[X010] When would Juno's builder_plans reminder fire, and when could the first protected Scoopie pay,
under each option? Reads Codex's committed autoplay report (screenshots/autoplay_report.json at 6762a034,
95.3 game min, Verdance), one-minute wallet snapshots.

Window: the reminder is only possible between the plates piece (Gantry Works wakes, hub_3_s) and the fuel
piece (Stack Works, hub_6_s), see _builder_ready in systems/glim/glim_guide.gd.

Finder overlay: the Parts Finder's find rate measured by tests/test_opus_x010.gd with the game's crew code
(2.7 finds/min at tier 0); yield per find is 2 * (1 + far bases) (robots/sphere/sphere_crew.gd _work),
far bases at time t = how many of hub_2_s..hub_6_s (main-path stops 2-6) have woken by t
(the snapshot 'hub' field is the Landing Yard level, not a base count). Two cases: bought at the Haul Bug plans (first_haulbug_s, its unlock)
and kept unspent (upper bound), or bought at Gantry (only finds after hub_3_s count).

Run: python3 tools/opus/x010/reminder_options.py screenshots/autoplay_report.json
"""
import json
import sys

FINDS_PER_MIN = 2.7  # tests/test_opus_x010.gd, 600 s, tier 0
FINDER_COST = (450, 15)

TABLE = (5000, 200)
RESERVE = (12500, 300)
SCOOPIE = (150, 30)

# name -> (cubes, parts, what it means)
OPTIONS = [
    ("0 now: table + reserve + Scoopie", (17650, 530)),
    ("A table + Scoopie (Parts), reserve kept for cubes", (17650, 230)),
    ("A2/B table + Scoopie, no reserve (relative to cost)", (5150, 230)),
    ("B' table price only (Parts >= plan cost)", (5000, 200)),
]


def snaps(d):
    return [e for e in d["log"] if "cubes" in e and "t" in e]


def first_and_count(w, c, p, extra=None):
    hits = [s for s in w if s["cubes"] >= c and s["parts_cur"] + (extra(s) if extra else 0) >= p]
    return (round(hits[0]["t"] / 60.0, 1) if hits else None), len(hits)


def finder_extra_stepwise(all_snaps, start_s, woke):
    acc = {}
    total = -FINDER_COST[1]
    prev = start_s
    for s in all_snaps:
        if s["t"] <= start_s:
            acc[s["t"]] = 0.0
            continue
        total += FINDS_PER_MIN * (s["t"] - prev) / 60.0 * 2 * (1 + max(0, s["hub"] - 1))
        prev = s["t"]
        acc[s["t"]] = total
    return lambda s: acc.get(s["t"], 0.0)


def main(path):
    d = json.load(open(path))
    S = snaps(d)
    lo, hi = d["hub_3_s"], d.get("hub_6_s") or d["game_time_s"]
    w = [s for s in S if lo <= s["t"] <= hi]
    woke = [d[f"hub_{k}_s"] for k in range(2, 7) if isinstance(d.get(f"hub_{k}_s"), (int, float))]
    print("far stops woke at (min):", [round(t / 60.0, 1) for t in woke])
    print(f"window Gantry {lo/60:.1f} -> Stack Works {hi/60:.1f} min: {len(w)} snapshots, "
          f"Parts peak {max(s['parts_cur'] for s in w):.0f}, cubes peak {max(s['cubes'] for s in w):,.0f}")
    gain = sum(max(0.0, b["parts_cur"] - a["parts_cur"]) for a, b in zip(w, w[1:]))
    spent = sum(max(0.0, a["parts_cur"] - b["parts_cur"]) for a, b in zip(w, w[1:]))
    mins = (w[-1]["t"] - w[0]["t"]) / 60.0
    print(f"autoplay Parts in window: +{gain:.0f} found (Lumi, net of same-minute spends), -{spent:.0f} spent, "
          f"{gain/mins:.1f}/min gross over {mins:.1f} min")
    pre = [s for s in S if s["t"] < lo]
    print(f"last snapshot before Gantry: {pre[-1]['t']/60:.1f} min, {pre[-1]['cubes']:,.0f} cubes, {pre[-1]['parts_cur']:.0f} Parts")
    print()
    print("| option | needs cubes / Parts | first minute | minutes of %d |" % len(w))
    print("|---|---|---|---|")
    for name, (c, p) in OPTIONS:
        f, n = first_and_count(w, c, p)
        print(f"| {name} | {c:,} / {p} | {f if f else 'never'} | {n} |")
    for label, start in (("finder from Haul Bug plans", d["first_haulbug_s"]), ("finder from Gantry", lo)):
        ex = finder_extra_stepwise(S, start, woke)
        for name, (c, p) in OPTIONS[:1] + OPTIONS[2:3]:
            f, n = first_and_count(w, c, p, ex)
            print(f"| {name} + {label} ({start/60:.1f} min) | {c:,} / {p} | {f if f else 'never'} | {n} |")
    print()
    print("protected first Scoopie after buying the table (needs reserve + Scoopie = 12,650 / 330 left over):")
    for label, ex in (("as is", None), ("finder from Haul Bug plans", finder_extra_stepwise(S, d["first_haulbug_s"], woke)),
                      ("finder from Gantry", finder_extra_stepwise(S, lo, woke))):
        f, n = first_and_count(w, 17650, 530, ex)
        f2, n2 = first_and_count(w, 5150, 230, ex)
        print(f"  {label}: table+protected Scoopie in one wallet 17,650/530 first {f}, {n} min;"
              f" first order exempt from reserve (C) 5,150/230 first {f2}, {n2} min")
    print()
    print("player buys the table at the reminder's first minute, then waits for the first protected Scoopie")
    print("(wallet after purchase = autoplay wallet - 5,000 / 200; protected order needs 12,650 / 330 left")
    print(" (Depot phase 12,650 / 380 ended at 46.5 min, before any reminder; 1,200,150 / 330 after Stack Works); C = first order needs only 150 / 30:")
    print("| reminder rule | finder | reminder (table bought) | first protected Scoopie (now) | with C |")
    print("|---|---|---|---|---|")
    for name, (c, p) in OPTIONS:
        for label, ex in (("none", lambda s: 0.0), ("from plans 18.1", finder_extra_stepwise(S, d["first_haulbug_s"], woke)),
                          ("from Gantry", finder_extra_stepwise(S, lo, woke))):
            buy = next((x for x in w if x["cubes"] >= c and x["parts_cur"] + ex(x) >= p), None)
            if not buy:
                print(f"| {name} | {label} | never | - | - |")
                continue
            after = [x for x in S if x["t"] >= buy["t"]]
            def first(need_c, need_p):
                for x in after:
                    nc = 1200150 if x["t"] > hi else need_c
                    if x["cubes"] - 5000 >= nc and x["parts_cur"] + ex(x) - 200 >= need_p:
                        return round(x["t"] / 60.0, 1)
                return "never (to %.1f)" % (S[-1]["t"] / 60.0)
            print(f"| {name} | {label} | {buy['t']/60:.1f} | {first(12650, 330)} | {first(150, 30)} |")
    print()
    print("finder Parts/min by far bases (2.7 finds/min):", {n: round(FINDS_PER_MIN * 2 * (1 + n), 1) for n in range(0, 6)})
    print("per-minute wallet in window (min, cubes, Parts, far bases, finder-from-plans extra):")
    ex = finder_extra_stepwise(S, d["first_haulbug_s"], woke)
    for s in w:
        far = sum(1 for t in woke if t <= s['t'])
        print(f"  {s['t']/60:5.1f} {s['cubes']:>11,.0f} {s['parts_cur']:>5.0f} far={far} +{ex(s):.0f}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "screenshots/autoplay_report.json")
