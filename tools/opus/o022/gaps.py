#!/usr/bin/env python3
"""[O022] Summarise first-hour traces written by tools/opus/o022/first_hour_run.gd.

python3 tools/opus/o022/gaps.py run1.json [run2.json ...]
Longest interval with no ready workbench row (no affordable action), longest wait on a purchase
card, time to first robot / second robot / Haul Bug, and cubes earned by minute 15/30/45/60.
"""
import json
import sys

BUY_CARDS = {"upgrade", "bench", "robot", "hub_level", "build", "tower"}


def runs_of(trace, pred):
    """Longest stretch of consecutive samples where pred holds: (seconds, start, end, sample)."""
    best = (0.0, None, None, None)
    start = None
    for i, s in enumerate(trace):
        if pred(s):
            if start is None:
                start = i
            end_t = trace[i + 1]["t"] if i + 1 < len(trace) else s["t"]
            d = end_t - trace[start]["t"]
            if d > best[0]:
                best = (d, trace[start]["t"], end_t, trace[start])
        else:
            start = None
    return best


def first(events, kind, n=1, what=None):
    k = 0
    for e in events:
        if e["kind"] == kind and (what is None or e["what"] == what):
            k += 1
            if k == n:
                return e["t"]
    return None


def at(trace, t):
    best = None
    for s in trace:
        if s["t"] <= t:
            best = s
    return best


def fmt(v):
    return "-" if v is None else f"{v / 60:.1f}"


def summary(path):
    d = json.load(open(path))
    tr, ev = d["trace"], d["events"]
    none = runs_of(tr, lambda s: not s["ready"])
    card = runs_of(tr, lambda s: s["card_type"] in BUY_CARDS and not s["ready"])
    stuck = runs_of(tr, lambda s: True and s is not None and False)
    # Longest time the card did not change.
    longest_card = (0.0, None, None)
    for a, b in zip([e for e in ev if e["kind"] == "card"], [e for e in ev if e["kind"] == "card"][1:] + [{"t": tr[-1]["t"], "what": "(end)"}]):
        if b["t"] - a["t"] > longest_card[0]:
            longest_card = (b["t"] - a["t"], a["what"], a["t"])
    marks = {m: at(tr, m * 60.0) for m in (15, 30, 45, 60)}
    return {
        "mode": d["mode"], "samples": len(tr), "end_min": tr[-1]["t"] / 60,
        "idle_at_min": None if d.get("idle_at", -1) < 0 else d["idle_at"] / 60,
        "robot1": first(ev, "robot", 1), "robot2": first(ev, "robot", 2), "haulbug": first(ev, "robot", 1, "haulbug"),
        "upgrades": sum(1 for e in ev if e["kind"] == "upgrade"),
        "no_action": none, "card_wait": card, "longest_card": longest_card,
        "earned": {m: (s["earned"] if s else None) for m, s in marks.items()},
        "card_at_60": tr[-1]["card"], "hexes_60": tr[-1]["hexes"], "robots_60": tr[-1]["robots"],
        "cubes_60": tr[-1]["cubes"], "parts_60": tr[-1]["parts"], "ready_60": tr[-1]["ready"],
    }


def main():
    rows = [summary(p) for p in sys.argv[1:]]
    print("| Player | 1st robot | 2nd robot | Haul Bug | Upgrades | Longest no affordable action | Longest purchase-card wait | Longest card | Card at end | Hexes | Robots | Earned 15/30/45/60 min |")
    print("|---|---|---|---|---|---|---|---|---|---|---|---|")
    for r in rows:
        na, cw, lc = r["no_action"], r["card_wait"], r["longest_card"]
        print(f"| {r['mode']} | {fmt(r['robot1'])} | {fmt(r['robot2'])} | {fmt(r['haulbug'])} | {r['upgrades']} | "
              f"{na[0] / 60:.1f} min ({fmt(na[1])}-{fmt(na[2])}, card {na[3]['card'] if na[3] else '-'}) | "
              f"{cw[0] / 60:.1f} min ({cw[3]['card'] if cw[3] else '-'}) | {lc[0] / 60:.1f} min ({lc[1]}) | {r['card_at_60']} | "
              f"{r['hexes_60']} | {r['robots_60']} | " + " / ".join("-" if v is None else f"{v:,.0f}" for v in r["earned"].values()) + " |")
    json.dump(rows, sys.stdout if False else open("/dev/null", "w"))


if __name__ == "__main__":
    main()
