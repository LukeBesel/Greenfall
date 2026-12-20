#!/usr/bin/env python3
"""[O111] Divergence timeline of two replay runs: per snapshot the number of differing paths, and each
path's first and last differing frame (transient = it agrees again later; persistent = still differs
at the end). Usage: python3 -I timeline.py A.jsonl B.jsonl [max_rows]"""
import json
import sys


def load(p):
    r = {}
    for line in open(p):
        d = json.loads(line)
        if "f" in d and "kv" in d:
            r[d["f"]] = d["kv"]
    return r


a, b = load(sys.argv[1]), load(sys.argv[2])
rows = int(sys.argv[3]) if len(sys.argv) > 3 else 40
first, last, counts = {}, {}, []
frames = sorted(set(a) & set(b))
for f in frames:
    ds = [k for k in set(a[f]) | set(b[f]) if not k.startswith("wall/") and a[f].get(k) != b[f].get(k)]
    counts.append((f, len(ds)))
    for k in ds:
        first.setdefault(k, f)
        last[k] = f
end = frames[-1] if frames else None
print("snapshots %d, frames with any difference %d, differing at the end %d" % (
    len(frames), sum(1 for _, n in counts if n), counts[-1][1] if counts else 0))
print("counts:", " ".join("%d:%d" % c for c in counts if c[1])[:1500])
order = sorted(first, key=lambda k: (first[k], k))
for k in order[:rows]:
    kind = "persistent" if last[k] == end else "transient"
    print("%6d..%-6d %-10s %s  A=%s B=%s" % (first[k], last[k], kind, k,
          a[first[k]].get(k, "-")[:40], b[first[k]].get(k, "-")[:40]))
print("paths %d (persistent %d)" % (len(order), sum(1 for k in order if last[k] == end)))
