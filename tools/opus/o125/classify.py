#!/usr/bin/env python3
"""O125: disagreement matrix from matrix_node.gd output. Usage: python3 -I classify.py run.json [--rows]"""
import json, sys

rows = json.load(open(sys.argv[1]))
head, cases = rows[0], rows[1:]

def best(files):
    """The best profile copy left: most worlds, then highest heirloom marker."""
    b = (0, 0)
    for k, v in files.items():
        if k == "broken" or v.get("junk"):
            continue
        b = max(b, (v["worlds"], v["heirloom"]))
    return b

def effective(files):
    """What a reader that tries main, .tmp, then .bak (O012 part 1 order) gets next time."""
    for k in ("main", "tmp", "bak"):
        v = files.get(k)
        if v and not v.get("junk"):
            return (v["worlds"], v["heirloom"])
    return (0, 0)

def card(c):
    return (c["worlds"], c["world"], c["cubes"], c["parts"], c["time_s"])

def short(files):
    out = []
    for k in ("main", "tmp", "bak", "broken"):
        if k in files:
            v = files[k]
            out.append("%s=%s" % (k, "junk" if v.get("junk") else "%dw/h%d%s" % (v["worlds"], v["heirloom"], "/" + v["name"][:3])))
    return " ".join(out) or "none"

flags_total = {}
lines = []
for r in cases:
    f = []
    c = r["cont"]
    avail = best(r["before"])
    cont = (c["worlds"], c["heirloom"])
    if avail > cont:
        f.append("CONT_BELOW_COPY")
    if card(r["title_other"]) != card(c["continue_card"]):
        f.append("TITLE_OTHER!=CONT")
    if card(c["title_active"]) != card(c["continue_card"]):
        f.append("TITLE_ACTIVE!=CONT")
    for tag in ("ren_other", "ren_active"):
        rr = r[tag]
        a = rr["after"]
        t = tag.upper()
        if rr["ok"] and r["before"] and best(r["before"]) == (0, 0):
            f.append(t + "_OVER_UNREADABLE")
        if not rr["ok"]:
            f.append(t + "_REFUSED")
        elif a["name"] != "Renamed":
            f.append(t + "_NAME_LOST")
        if (a["worlds"], a["heirloom"]) < cont:
            f.append(t + "_LOSES_VS_CONT")
        if best(rr["files"]) < avail:
            f.append(t + "_DESTROYS_COPY")
        elif effective(rr["files"]) < avail:
            f.append(t + "_MASKS_COPY")
    fl = r.get("fly", {})
    if fl.get("ok") and not fl.get("already_on_ochre") and fl.get("slot") != 1:
        f.append("FLIGHT_NEW_OCHRE_SLOT%d" % fl["slot"])
    for x in f:
        flags_total[x] = flags_total.get(x, 0) + 1
    r["flags"] = f
    lines.append("%-9s %-8s | before %-30s | cont %s %dw %-8s h%d | title_o %dw %-8s | ren_o %s -> %-34s | ren_a %s -> %-34s | %s" % (
        r["main"], r["bak"], short(r["before"]), "ok" if c["ok"] else "NO", c["worlds"], c["world"], c["heirloom"],
        r["title_other"]["worlds"], r["title_other"]["world"],
        "ok" if r["ren_other"]["ok"] else "NO", short(r["ren_other"]["files"]),
        "ok" if r["ren_active"]["ok"] else "NO", short(r["ren_active"]["files"]), ",".join(f) or "-"))

print("copies:", json.dumps(head["copies"]))
print("\n".join(lines))
print("\nflag counts over %d cases:" % len(cases))
for k in sorted(flags_total):
    print("  %-26s %d" % (k, flags_total[k]))
