"""O122: summarise scan_matrix rows. python3 -I tools/opus/o122/classify.py /tmp/o122.json

Truth of the O012 seed: slot 0 = Verdance, slot 1 = Ochre. A row is
- "readonly_fail" if any snapshot key changed or live != cold scan,
- "wrong_offer" if a slot is offered with a planet other than its truth,
- "ochre_lost_offered" if the game's list lacks slot 1 and the scan offers slot 1 as ochre,
- "ochre_lost_not_offered" if the game's list lacks slot 1 and slot 1 is not offered (status says why).
"""
import json, sys, collections

TRUTH = {0: "verdance", 1: "ochre"}
rows = json.load(open(sys.argv[1]))
c = collections.Counter()
why = collections.Counter()
status = collections.Counter()
examples = {}
for r in rows:
    key = "+".join(f"{d}:{k}" for d, k in zip(r["damage"], r["kinds"])) or "pristine"
    if r["changed"] or not r["live_eq_cold"]:
        c["readonly_fail"] += 1
        examples.setdefault("readonly_fail", key)
    listed = [int(s) for s in r["listed"]]
    for cand in r["candidates"]:
        status[(int(cand["slot"]), cand["kind"], cand["status"])] += 1
        if cand["status"] == "offer" and TRUTH.get(int(cand["slot"])) != cand["planet"]:
            c["wrong_offer"] += 1
            examples.setdefault("wrong_offer", key)
    if 1 not in listed:
        s1 = [x for x in r["candidates"] if int(x["slot"]) == 1]
        if s1 and s1[0]["status"] == "offer":
            c["ochre_lost_offered"] += 1
        else:
            c["ochre_lost_not_offered"] += 1
            st = s1[0]["status"] if s1 else "no files"
            why[st] += 1
            examples.setdefault("ochre_lost_not_offered:" + st, key)
    lone = [x for x in r["candidates"] if x["kind"] == "lone_backup"]
    for x in lone:
        c["lone_backup_%s" % x["status"]] += 1
        examples.setdefault("lone_backup_%s" % x["status"], key)
    if not r["candidates"]:
        c["no_candidates"] += 1
print("rows", len(rows))
for k, v in sorted(c.items()):
    print(f"  {k}: {v}")
print("ochre lost and not offered, by slot-1 status:", dict(why))
print("candidate (slot, kind, status) counts:")
for k, v in sorted(status.items()):
    print(f"  {k}: {v}")
print("examples:")
for k, v in sorted(examples.items()):
    print(f"  {k}: {v}")
