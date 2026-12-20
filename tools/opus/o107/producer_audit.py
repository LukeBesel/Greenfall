#!/usr/bin/env python3
"""O107: for every achievement / goal / request condition, list the production code that can
raise its stat or flag. Flags conditions with no producer, or whose only producers are retired
detector / dig / buried-part code. Read-only; run from the repo root:
    python3 -I tools/opus/o107/producer_audit.py [--json]
"""
import json, os, re, sys

ROOT = os.getcwd()
SKIP_DIRS = {"addons", "tests", "tools", ".godot", "docs", "website", "studio"}
# Functions / files whose only job is the retired detector / dig / buried-part loop.
RETIRED = [("player/patch.gd", "_on_part_found"), ("player/detector.gd", "*"),
           ("systems/events.gd", "_start_signal"), ("systems/events.gd", "_update_signal")]


def gd_files():
    for d, subs, files in os.walk(ROOT):
        rel = os.path.relpath(d, ROOT)
        top = rel.split(os.sep)[0]
        if top in SKIP_DIRS:
            subs[:] = []
            continue
        for f in files:
            if f.endswith(".gd"):
                yield os.path.relpath(os.path.join(d, f), ROOT)


def func_at(lines, i):
    for j in range(i, -1, -1):
        m = re.match(r"\s*(?:static\s+)?func\s+(\w+)", lines[j])
        if m:
            return m.group(1)
    return "<top>"


def producers(key, kind):
    """Lines that write stat `key` (inc_stat / stats[key] =) or flag `key` (flags[key] =)."""
    out = []
    k = re.escape(key)
    if kind == "stat":
        pats = [rf'inc_stat\(\s*"{k}"', rf'stats\[\s*"{k}"\s*\]\s*[+\-]?=', rf'stats\.{k}\s*[+\-]?=',
                rf'"add_stat"\s*:\s*"{k}"']
    else:
        pats = [rf'flags\[\s*"{k}"\s*\]\s*=', rf'flags\.{k}\s*=', rf'Once\.take\(\s*"{k}"']
        # Dynamic flag families: flags["egg_" + id] = true, flags["bloom_" + id] = true.
        for pre in ("egg_", "bloom_"):
            if key.startswith(pre):
                pats.append(rf'flags\[\s*"{pre}"\s*\+')
    rx = re.compile("|".join(pats))
    for f in gd_files():
        lines = open(os.path.join(ROOT, f), encoding="utf-8").read().splitlines()
        for i, ln in enumerate(lines):
            if rx.search(ln) and not ln.lstrip().startswith("#"):
                out.append((f, i + 1, func_at(lines, i)))
    return out


def retired(p):
    f, _, fn = p
    return any(f == rf and (rfn == "*" or fn == rfn) for rf, rfn in RETIRED)


def conditions():
    a = json.load(open(os.path.join(ROOT, "data/achievements.json")))["achievements"]
    for x in a:
        c = x.get("cond", {})
        if c.get("type") in ("stat", "flag") and c.get("key"):
            yield ("achievement", x["id"], c["type"], c["key"])
    g = json.load(open(os.path.join(ROOT, "data/goals.json")))
    def walk(o):
        if isinstance(o, dict):
            if "id" in o and o.get("type") in ("stat", "flag") and o.get("key"):
                yield ("goal", o["id"], o["type"], o["key"])
            for v in o.values():
                yield from walk(v)
        elif isinstance(o, list):
            for v in o:
                yield from walk(v)
    yield from walk(g)
    ev = json.load(open(os.path.join(ROOT, "data/events.json")))
    for t in ev.get("contracts", {}).get("templates", []) if isinstance(ev.get("contracts"), dict) else []:
        if t.get("stat"):
            yield ("request", t["id"], "stat", t["stat"])


def main():
    rows = []
    for src, cid, kind, key in conditions():
        ps = producers(key, kind)
        live = [p for p in ps if not retired(p)]
        verdict = "ok" if live else ("RETIRED-ONLY" if ps else "NO-PRODUCER")
        rows.append({"source": src, "id": cid, "kind": kind, "key": key, "verdict": verdict,
                     "live": ["%s:%d %s" % p for p in live], "retired": ["%s:%d %s" % p for p in ps if retired(p)]})
    if "--json" in sys.argv:
        print(json.dumps(rows, indent=1))
        return
    for r in rows:
        if r["verdict"] != "ok" or r["retired"]:
            print("%-11s %-22s %-4s %-26s %-12s live=%s retired=%s" % (r["source"], r["id"], r["kind"], r["key"], r["verdict"], r["live"], r["retired"]))
    bad = [r for r in rows if r["verdict"] != "ok"]
    print("conditions=%d ok=%d flagged=%d" % (len(rows), len(rows) - len(bad), len(bad)))


main()
