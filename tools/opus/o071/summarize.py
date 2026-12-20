#!/usr/bin/env python3
"""[O071] Summarise a trace_run.gd JSONL: card timeline, dead stretches >= MIN_S, reasons, broke counterfactuals.
usage: python3 -I tools/opus/o071/summarize.py run.jsonl [MIN_S]"""
import json, sys, collections
path = sys.argv[1]
min_s = float(sys.argv[2]) if len(sys.argv) > 2 else 4.0
cards, stretches, bad, broke, summ = [], [], [], [], None
for line in open(path):
    try:
        d = json.loads(line)
    except ValueError:
        continue
    ev = d.get("ev")
    if ev == "card": cards.append(d)
    elif ev == "stretch": stretches.append(d)
    elif ev == "bad": bad.append(d)
    elif ev == "bad_broke": broke.append(d)
    elif ev == "summary": summ = d
print("summary:", summ)
print("cards:")
for c in cards: print("  %7.1f min %-8s %-16s %s" % (c["t"] / 60, c.get("planet", ""), c["card"], c.get("text", "")))
print("dead stretches >= %.0f s (game s):" % min_s)
for s in stretches:
    if s["len"] >= min_s: print("  %7.1f min len %6.1f s %-16s %s" % (s["t0"] / 60, s["len"], s["card"], s["why"]))
agg = collections.Counter((b["card"], b["why"].split("(")[0][:70]) for b in broke)
print("broke counterfactual failures:")
for (c, w), n in agg.most_common(): print("  %4d %-16s %s" % (n, c, w))
