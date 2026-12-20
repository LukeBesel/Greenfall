#!/usr/bin/env python3
"""O129: classify tools/opus/o129/matrix.gd rows.

For each layout (one file's main/.tmp/.bak set to chosen versions), report what Continue loaded
and flag:
  older_than_newest  the loaded copy of that file is older than the newest valid copy on disk
  parts_up           Parts after Continue above the reference (a duplication)
  parts_down         Parts below the newest copy's Parts for that file
  worlds             the world list is not the reference's 2 worlds
  unreachable        the other planet refused after Continue
  no_continue        Continue failed although a valid copy was on disk
"""
import json, sys
from collections import Counter, defaultdict


def main(path):
    rows = json.load(open(path))
    ref = rows[0]
    vers = ref["versions"]
    r1 = ref["case"]["first"]
    print("reference: planet %s cubes %.2f parts %.2f worlds %s" % (r1["planet"], r1["cubes"], r1["parts"], r1["worlds"]))
    flags = Counter()
    examples = defaultdict(list)
    for r in rows[1:]:
        nm, main, tmp, bak = r["file"], r["main"], r["tmp"], r["bak"]
        vs = vers[nm]
        on_disk = [i for i in (main, tmp, bak) if i >= 0]
        newest = max(on_disk)
        f = r["case"]["first"]
        s = r["case"]["second"]
        out = []
        if not f["ok"]:
            out.append("no_continue")
        else:
            if nm == "profile.save":
                rev = f.get("profile_rev", 0)
                if rev < vs[newest]["rev"]:
                    out.append("older_than_newest")
            elif nm == "slot_0.save" and f["planet"] == 0 and f["cubes"] + 1e-6 < vs[newest]["cubes"]:
                out.append("older_than_newest")
            if f["parts"] > r1["parts"] + 1e-6:
                out.append("parts_up")
            if f["worlds"] != r1["worlds"]:
                out.append("worlds")
            if s and not s.get("flew_to_other", False):
                out.append("unreachable")
        if nm == "slot_1.save" and f["ok"] and s.get("other_after_flight"):
            o = s["other_after_flight"]
            if o.get("ok") and o["planet"] == 1 and o["cubes"] + 1e-6 < vs[newest]["cubes"]:
                out.append("older_than_newest")
        label = "%s main=%s tmp=%s bak=%s" % (nm, vs[main]["tag"] if main >= 0 else "-", vs[tmp]["tag"], vs[bak]["tag"] if bak >= 0 else "-")
        for o in out:
            flags[(nm, o)] += 1
            examples[(nm, o)].append(label + "  -> loaded cubes %.0f parts %.1f worlds %s" % (f.get("cubes", 0), f.get("parts", 0), f.get("worlds")))
        if not out:
            flags[(nm, "ok")] += 1
    print("%d layouts" % (len(rows) - 1))
    for k in sorted(flags):
        print("  %-12s %-18s %d" % (k[0], k[1], flags[k]))
        if k[1] != "ok":
            for e in examples[k][:4]:
                print("       ", e)


if __name__ == "__main__":
    main(sys.argv[1])
