#!/usr/bin/env python3
"""O025: summarize parts_run.gd traces (Parts sources, spends, Parts-only waits, milestones)."""
import json, sys


def mins(s):
    return f"{s / 60:5.1f}"


def main(paths):
    for p in paths:
        d = json.load(open(p))
        tr, ev = d["trace"], d["events"]
        end = tr[-1]["t"]
        print(f"\n=== {d['mode']} ({mins(end)} min of play) ===")
        inc = sum(d["income"].values())
        print(f"Parts in {inc:.0f}:")
        for k, v in sorted(d["income"].items(), key=lambda kv: -kv[1]):
            print(f"  {v:8.0f}  {v / inc:5.1%}  {k}")
        print(f"Parts out {sum(d['spend'].values()):.0f}:")
        for k, v in sorted(d["spend"].items(), key=lambda kv: -kv[1])[:8]:
            print(f"  {v:8.0f}  {k}")
        print("Parts-only waits (row short only of Parts, cubes in hand), minutes:")
        for k, v in sorted(d["parts_wait"].items(), key=lambda kv: -kv[1])[:8]:
            print(f"  {mins(v)}  {k}")
        blocked = sum(5 for s in tr if s["ready"] == 0 and s["parts_only"])
        any_parts = sum(5 for s in tr if s["parts_only"])
        print(f"time with a Parts-only row: {mins(any_parts)} min; with nothing ready AND a Parts-only row: {mins(blocked)} min")
        first = next((s["t"] for s in tr if s["finder"] > 0), None)
        print("finder hired at", mins(first) if first else "never")
        for e in ev:
            if e["kind"] in ("robot",) or (e["kind"] == "upgrade" and any(x in e["what"] for x in ("bay", "bot_bay", "scanner", "detector", "workshop"))):
                print(f"  {mins(e['t'])} {e['kind']} {e['what']}")
        for m in (15, 30, 45, 60, 75, 90):
            s = next((x for x in tr if x["t"] >= m * 60), None)
            if s:
                print(f"  t={m:2} min parts={s['parts']:7.0f} cubes={s['cubes']:9.0f} robots={s['robots']} hexes={s['hexes']} far={s['far']} card={s['card']}")


if __name__ == "__main__":
    main(sys.argv[1:])
