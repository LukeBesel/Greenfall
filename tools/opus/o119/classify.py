#!/usr/bin/env python3
"""O119: classify run_case.sh outputs. Usage: classify.py RUNDIR [--json]"""
import json, sys, glob, os

def lines(path, tag):
    out = []
    if os.path.exists(path):
        for l in open(path, errors="replace"):
            if l.startswith(tag + " "):
                out.append(json.loads(l[len(tag) + 1:]))
    return out

def main():
    d = sys.argv[1]
    rows = []
    for case in sorted(glob.glob(os.path.join(d, "*_case.log"))):
        key = os.path.basename(case)[:-len("_case.log")]
        c = lines(case, "O119_CASE")
        e = lines(case, "O119_ERR")
        k = lines(os.path.join(d, key + "_cont.log"), "O119_CONTINUE")
        if not c:
            rows.append({"case": key, "class": "NO-CASE", "err": e})
            continue
        c = c[-1]
        b, a = c["before"], c["after_buy"]
        r = {"case": key, "t": c["t"], "at": c["at"], "started": c["started"], "quit_wrote": c["quit_wrote"],
             "phase": {x: c["at_quit"][x] for x in ("loader", "stage", "in_flight", "launching", "scene")}, "err": e}
        if not os.path.exists(os.path.join(d, key + "_cont.log")):
            r["class"] = "NOT-RUN"
        elif not k or not k[-1].get("offered"):
            r["class"] = "NO-CONTINUE"
        else:
            L = k[-1]["ledger"]
            if L["planet"] != b["planet"]:
                # Committed trip: judge the purchase by the source world's own file (wallets are per planet).
                src = L["slots"].get(str(b["stamp"]["slot"]), {})
                L = dict(L, buy_level=src.get("buy_level", -1), cubes=src.get("cubes", -1.0))
                r["judged_by"] = "source slot %s file" % b["stamp"]["slot"]
            kept = L["buy_level"] == a["buy_level"] and abs(L["cubes"] - a["cubes"]) < 1e-6
            back = L["buy_level"] == b["buy_level"] and abs(L["cubes"] - b["cubes"]) < 1e-6
            if L["buy_level"] > a["buy_level"] or L["cubes"] > b["cubes"] + 1e-6:
                cls = "DUPLICATED"
            elif kept:
                cls = "kept"
            elif back:
                cls = "rolled-back"
            else:
                cls = "LOST" if L["buy_level"] < a["buy_level"] and L["cubes"] < b["cubes"] - 1e-6 else "MISMATCH"
            r["class"] = cls
            r["resume"] = {x: k[-1]["ledger"][x] for x in ("planet", "worlds", "hub", "rocket_site", "buy_level", "cubes", "arrived_from_rocket")}
        rows.append(r)
    if "--json" in sys.argv:
        print(json.dumps(rows, indent=1))
        return
    for r in rows:
        print("%-14s %-12s wrote=%-5s phase=%s resume=%s %s" % (r["case"], r["class"], r.get("quit_wrote"), r.get("phase"), r.get("resume"), r["err"] or ""))

main()
