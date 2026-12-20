"""O123: base vs patched outcome per verdict class. python3 -I compare.py BASE.json PATCHED.json"""
import json, sys
def agg(fn):
    rows = json.load(open(fn)); out = {}
    for r in rows:
        b = r["base"]
        key = "O012 profile pairs" if r["case"].startswith("pair") else ("undetectable" if r["expect"] == "undetectable" else ("unique recovery" if r["ok"] else "refused"))
        a = out.setdefault(key, {"cases": 0, "second world": 0, "Parts above intact": 0, "same as intact": 0, "a flight refused": 0, "no Continue": 0, "second world after rewrite": 0})
        a["cases"] += 1; a["second world"] += b["dup"]; a["same as intact"] += bool(b.get("same_as_intact"))
        a["a flight refused"] += any(not f["flew"] for f in b["flights"]); a["no Continue"] += not b["continue"]
        a["Parts above intact"] += b.get("parts_delta", 0) > 1e-6
        a["second world after rewrite"] += b["after_rewrite"]["dup"]
    return rows, out
for label, fn in (("base", sys.argv[1]), ("patched", sys.argv[2])):
    rows, out = agg(fn)
    print("\n%s (%s)" % (label, fn))
    print("| class | " + " | ".join(next(iter(out.values())).keys()) + " |")
    print("|---" * (1 + len(next(iter(out.values())))) + "|")
    for k, v in out.items():
        print("| %s | %s |" % (k, " | ".join(str(x) for x in v.values())))
    if label == "patched":
        for r in rows:
            b = r["base"]
            if b["dup"] or (b.get("parts_delta", 0) > 1e-6 and r["expect"] != "undetectable" and not (r["ok"] and r.get("adopted", {}).get("consistent"))):
                print("RESIDUAL", r["profile"], r["mode"], r["case"], b["dup"], b.get("parts_delta"))
