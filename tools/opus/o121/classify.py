"""O121: print the equivalence classes and per-history evidence from the O121_OUT dump.
python3 -I tools/opus/o121/classify.py /tmp/o121.json"""
import json, sys

d = json.load(open(sys.argv[1]))
h = d["histories"]
keys = {}
for name, e in sorted(h.items()):
    keys.setdefault(e["key"], []).append(name)
print("| class | histories | deliberate+loss | game: card / worlds / Continue slot |")
print("| --- | --- | --- | --- |")
for i, (k, names) in enumerate(sorted(keys.items(), key=lambda kv: kv[1][0])):
    mixed = any(n.startswith("D") for n in names) and any(n.startswith("L") for n in names)
    games = sorted({json.dumps(h[n]["game"], sort_keys=True) for n in names})
    g = "; ".join(
        "%s/%d/%s" % ("empty" if x["empty_card"] else ("unreadable" if x["unreadable_card"] else "card"), x["worlds"],
                      x["continue_slot"] if x["continue"] else "none") for x in map(json.loads, games))
    print("| C%02d | %s | %s | %s |" % (i + 1, ", ".join(names), "**yes**" if mixed else "", g))
print()
print("| history | files | profile main/tmp/bak | main kind | listed worlds (main/tmp/bak order) | orphans |")
print("| --- | --- | --- | --- | --- | --- |")
for name, e in sorted(h.items()):
    s = e["sig"]
    m = s["main"]
    kind = "none" if not m else ("fresh" if m["fresh"] else "%dw left%d%s" % (m["worlds"], m["left"], " receipt" if m["receipt"] else ""))
    if m and not m["first_slot_zero"]:
        kind += " slot!=0"
    print("| %s | %s | %s | %s | %s | %s |" % (name, " ".join(e["files"]) or "(none)", s["profile"], kind,
          "; ".join(s["listed"]) or "-", "; ".join(s["orphans"]) or "-"))
if "resurrection" in d:
    print("\nresurrection sync results:", json.dumps(d["resurrection"], sort_keys=True))
