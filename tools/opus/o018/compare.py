#!/usr/bin/env python3
"""O018: compare each profile's stops inside a sequence with the same profile alone in a fresh
process. Values that differ between the two lone runs (refNa vs refNb) are noise and skipped.
Usage: compare.py WORKDIR  -> prints suspects, writes WORKDIR/o018_compare.json"""
import json, sys, os, collections
W = sys.argv[1]
load = lambda n: json.load(open(os.path.join(W, n + ".json")))
def stops(run):
    return {(s["stage"], s["profile"]): s["fp"] for s in load(run) if "fp" in s}
out = collections.defaultdict(list)
for p in (1, 2, 3):
    a, b = stops(f"ref{p}a"), stops(f"ref{p}b")
    for stage in ("game", "title_after"):
        ra, rb = a[(stage, p)], b[(stage, p)]
        noisy = {k for k in set(ra) | set(rb) if ra.get(k) != rb.get(k)}
        for seq in ("seq123", "seq231", "seq312"):
            order = [int(c) for c in seq[3:]]
            pos = order.index(p)
            s = stops(seq)[(stage, p)]
            for k in sorted(set(ra) | set(s)):
                if k in noisy or ra.get(k) == s.get(k):
                    continue
                out[(p, stage, k)].append({"seq": seq, "after": order[:pos], "alone": (ra.get(k) or "")[:300], "in_seq": (s.get(k) or "")[:300]})
res = []
for (p, stage, k), v in sorted(out.items()):
    res.append({"profile": p, "stage": stage, "key": k, "runs": v})
    firsts = [r for r in v if r["after"]]
    print(f"p{p} {stage:11s} {k}  differs in {len(v)} seq ({', '.join(r['seq'] for r in v)}); first-visit diffs: {sum(1 for r in v if not r['after'])}")
json.dump(res, open(os.path.join(W, "o018_compare.json"), "w"), indent=1)
print(len(res), "suspect values")
