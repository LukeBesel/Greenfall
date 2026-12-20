#!/usr/bin/env python3
"""O012: classify the matrix rows (tools/opus/o012/matrix_node.gd output).
Usage: python3 -I tools/opus/o012/classify.py ROWS.json"""
import json, sys, collections

rows = json.load(open(sys.argv[1]))
ref = rows[0]
REF_PARTS = ref["first"]["parts"] + ref["first"]["carry"]
GOOD = {"profile.save", "profile.save.bak", "slot_0.save", "slot_0.save.bak", "slot_1.save", "slot_1.save.bak"}


def alive(r, name):
    if name not in r["damage"]:
        return True
    return False


def faults(r):
    out = []
    f, s = r["first"], r["second"]
    v_alive = alive(r, "slot_0.save") or alive(r, "slot_0.save.bak")
    o_alive = alive(r, "slot_1.save") or alive(r, "slot_1.save.bak")
    prof_alive = alive(r, "profile.save") or alive(r, "profile.save.bak")
    if not f["ok"]:
        if v_alive or o_alive:
            out.append("no-continue-with-a-good-copy")
        return out
    if f["worlds"] < 2 and prof_alive:
        out.append("profile-forgot-a-world (good profile copy left)")
    elif f["worlds"] < 2:
        out.append("profile-forgot-a-world (both profile copies damaged)")
    for led in (f, s, s.get("other_after_flight") or {}):
        if not led:
            continue
        if led.get("planet") == 0 and led.get("marker") is None and v_alive:
            out.append("fresh-verdance-over-a-good-copy")
        if led.get("planet") == 1 and led.get("marker") is None and o_alive:
            out.append("fresh-ochre-over-a-good-copy")
        if led.get("slot", 0) >= 2:
            out.append("second-ochre-world (slot %d)" % led["slot"])
        tot = led.get("parts", 0) + led.get("carry", 0)
        if tot > REF_PARTS + 1e-6:
            out.append("parts-duplicated (+%g)" % (tot - REF_PARTS))
    if not s.get("flew_to_other", True):
        out.append("other-planet-unreachable")
    return sorted(set(out))


by = collections.defaultdict(list)
for r in rows[1:]:
    for x in faults(r):
        by[x].append("%s:%s" % ("+".join(r["damage"]), "+".join(r["kinds"])))
print("cases", len(rows) - 1)
for k, v in sorted(by.items()):
    print("%-55s %4d  e.g. %s" % (k, len(v), ", ".join(v[:4])))
