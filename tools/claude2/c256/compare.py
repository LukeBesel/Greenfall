#!/usr/bin/env python3
"""C257/C259: compare verdict tables of fix combinations (output of tests/test_c2_256.gd C256_OUT).

  python3 -I tools/claude2/c256/compare.py TABLE.tsv [TABLE2.tsv ...]

Prints, per configuration, the number of violating rows by class, then every INTERACTION:
a row that is ok under a configuration but violates under a superset of it (a fix made worse
by another), and every row fixed only by a combination (violates under each proper subset
that was run, ok under the union).
"""
import sys, collections
rows = collections.defaultdict(dict)
for path in sys.argv[1:]:
    for line in open(path, encoding="utf-8"):
        c = line.rstrip("\n").split("\t")
        if len(c) >= 3 and c[1] != "swap" and not c[1].endswith("_summary") and c[0] != "restore":
            rows[c[0]][c[1]] = c[2]
def cls(v): return "ok" if v.startswith("ok") else v.split("-")[0].split("(")[0]
def parts(cfg): return frozenset() if cfg == "base" else frozenset(cfg.replace("O029v2", "O029").split("+"))
cfgs = list(rows)
print("config\trows\tok\tDUP\tLOSS\tBLOCKED\tMIX")
for c in cfgs:
    k = collections.Counter(cls(v) for v in rows[c].values())
    print("\t".join([c, str(len(rows[c]))] + [str(k[x]) for x in ["ok", "DUP", "LOSS", "BLOCKED", "MIX"]]))
print("\nINTERACTIONS (ok under a subset, violating under a superset):")
n = 0
for a in cfgs:
    for b in cfgs:
        if a != b and parts(a) < parts(b):
            for r, v in rows[a].items():
                w = rows[b].get(r)
                if w is not None and cls(v) == "ok" and cls(w) != "ok":
                    n += 1; print(f"  {r}: {a}={v} -> {b}={w}")
print(f"  total {n}")
print("\nCHANGED VIOLATION (violating under both, different verdict):")
seen = collections.Counter()
for a in cfgs:
    for b in cfgs:
        if a != b and parts(a) < parts(b):
            for r, v in rows[a].items():
                w = rows[b].get(r)
                if w is not None and cls(v) != "ok" and cls(w) != "ok" and v != w:
                    seen[(a, b, v, w)] += 1
for (a, b, v, w), k in sorted(seen.items()): print(f"  {k:4d} rows  {a} -> {b}: {v} -> {w}")
print("\nFIXED ONLY BY A COMBINATION:")
n = 0
for b in cfgs:
    subs = [a for a in cfgs if parts(a) < parts(b)]
    if len(parts(b)) < 2: continue
    for r, w in rows[b].items():
        if cls(w) == "ok" and subs and all(cls(rows[a].get(r, "ok")) != "ok" for a in subs):
            n += 1; print(f"  {r}: ok under {b}, violating under all of {len(subs)} subsets run")
print(f"  total {n}")
