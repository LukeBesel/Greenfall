#!/usr/bin/env python3
"""Table of the lost player's runs (tools/lost_check.sh): one line per story step.
lost_table.py LOG..."""
import json, sys

print("| step | min | after Continue: guide / place | says | standing still: nudge, spoken help | nags | after walking off | marker followed | second Continue |")
print("|---|---:|---|---|---|---|---|---|---|")
rows = [json.loads(l[11:]) for f in sys.argv[1:] for l in open(f, errors="replace") if l.startswith("[lost] ROW ")]
for r in sorted(rows, key=lambda r: (r["min"], r["point"])):

    def look(p):
        s = r.get(p, {}).get("last", {})
        where = "marker %d m" % s["beam"] if s.get("beam", -1) >= 0 else "hex %d m" % s["hex"] if s.get("hex", -1) >= 0 else "NO PLACE"
        return " / ".join(x.replace("\n", " ") for x in [s.get("title", ""), s.get("hint") or s.get("why", "")] if x) + " (" + where + ")"

    def first(p):
        d = r.get(p)
        return "%.0f s / %.0f s" % (d["first"], d["place"]) + (", blank %.0f s" % d["blank"] if d["blank"] > 5 else "") if d else "-"
    idle = r.get("idle", {})
    said = ["%.0f s %s: %s" % (b[0], b[1], b[2].replace("\n", " ")) for b in idle.get("bar", [])]
    nag = [n for p in r.values() if isinstance(p, dict) for n in p.get("nag", [])]
    reach = r.get("reach")
    went = "%d m to %d m left, %s" % (reach["from"], reach["left"], reach["prompt"] or ("trash to lift" if reach["lift"] else "no prompt")) if reach else "nothing to follow"
    print("| %s %s | %s | %s | %s | %s; %s | %s | %s | %s | %s, %s |" % (r["point"], r["card"], r["min"], first("continue"), look("continue"),
          ", ".join("%.0f s" % n for n in idle.get("nudges", [])) or "no nudge", "; ".join(said) or "silent", "; ".join(nag) or "no", look("away"), went, first("again"), look("again")))
