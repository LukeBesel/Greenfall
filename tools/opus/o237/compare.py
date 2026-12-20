#!/usr/bin/env python3
"""[O237] Compare card sequences of test_opus_237 runs between patch configurations.

usage: python3 -I compare.py <dir with LABEL.jsonl> LABEL [LABEL ...]
The first label is the reference. For each other label: how many runs end at Mk VII,
how many card sequences / hint sequences differ from the reference, the flight and
LOCAL-step deltas, and a few example diffs.
"""
import json, os, sys
from collections import Counter


def load(d, label):
    out = {}
    for line in open(os.path.join(d, label + ".jsonl")):
        line = line.strip()
        if line:
            r = json.loads(line)
            out[(r["table"], r["save"])] = r
    return out


def main():
    d, labels = sys.argv[1], sys.argv[2:]
    runs = {l: load(d, l) for l in labels}
    ref = labels[0]
    for l in labels:
        rs = runs[l]
        ok = sum(1 for r in rs.values() if r["ok"])
        lost = sum(1 for k, r in rs.items() if r["local_before_first_flight"] > 0 and "beat" in k[1] and "cur0" not in k[1])
        why = Counter(r["why"].split(":")[0][:60] for r in rs.values() if not r["ok"])
        fl = sum(r["flights"] for r in rs.values()); mp = sum(r.get("map", 0) for r in rs.values())
        loc = sum(r["local"] for r in rs.values())
        print(f"== {l}: runs {len(rs)}, Mk VII {ok}, charted-frontier runs with LOCAL before first flight {lost}, flights {fl} (map-hint flights {mp}), local steps {loc}")
        for w, n in why.most_common(5):
            print(f"   fail x{n}: {w}")
        if l == ref:
            continue
        dseq = [k for k in rs if k in runs[ref] and rs[k]["seq"] != runs[ref][k]["seq"]]
        dh = [k for k in rs if k in runs[ref] and rs[k]["hints"] != runs[ref][k]["hints"]]
        by_table = Counter(k[0] for k in dseq)
        print(f"   vs {ref}: card sequences differ {len(dseq)} {dict(by_table)}, hint sequences differ {len(dh)}")
        for k in dseq[:3]:
            print(f"   {k[0]} {k[1]}\n     {ref}: {' '.join(runs[ref][k]['seq'])}\n     {l}: {' '.join(rs[k]['seq'])}")
        for k in dh[:2]:
            print(f"   hint {k[0]} {k[1]}\n     {ref}: {runs[ref][k]['hints']}\n     {l}: {rs[k]['hints']}")


if __name__ == "__main__":
    main()


def additivity(d, base, combined, singles):
    """Per run: which single fixes change the card sequence vs base, and does the combined
    configuration equal the single one when only one fix acts (else: an interaction region)."""
    b, c = load(d, base), load(d, combined)
    s = {n: load(d, n) for n in singles}
    rows = Counter()
    examples = {}
    for k in b:
        acting = tuple(n for n in singles if s[n][k]["seq"] != b[k]["seq"])
        if not acting:
            verdict = "same" if c[k]["seq"] == b[k]["seq"] else "combined differs while no single fix acts"
        elif len(acting) == 1:
            verdict = "equals the single fix" if c[k]["seq"] == s[acting[0]][k]["seq"] else "differs from the only acting fix"
        else:
            eq = [n for n in acting if c[k]["seq"] == s[n][k]["seq"]]
            verdict = "several act; combined equals " + (",".join(eq) if eq else "none of them")
        rows[(acting, verdict)] += 1
        examples.setdefault((acting, verdict), k)
    for (acting, verdict), n in sorted(rows.items(), key=lambda x: -x[1]):
        k = examples[(acting, verdict)]
        print(f"  {n:4d}  acting={'+'.join(acting) or '-'}: {verdict}   e.g. {k[0]} {k[1]}")
    return rows, examples


if __name__ == "__main__" and os.environ.get("O237_ADDITIVITY"):
    a = os.environ["O237_ADDITIVITY"].split(",")
    additivity(sys.argv[1], a[0], a[1], a[2:])


def worse(d, combined, others):
    """Runs where the combined configuration needs more flights, map-hint flights or local steps
    than some other configuration (a fix combination that undoes part of another fix's gain)."""
    c = load(d, combined)
    o = {n: load(d, n) for n in others}
    cnt = Counter()
    ex = {}
    for k, r in c.items():
        for n, rs in o.items():
            for m in ("flights", "map", "local"):
                if r.get(m, 0) > rs[k].get(m, 0):
                    cnt[(n, m)] += 1
                    ex.setdefault((n, m), (k, rs[k], r))
    for (n, m), v in sorted(cnt.items()):
        k, a, b = ex[(n, m)]
        print(f"  {combined} needs more {m} than {n} in {v} runs, e.g. {k[0]} {k[1]}: {a.get(m)} -> {b.get(m)}\n     {n}: {' '.join(a['seq'])}\n     {combined}: {' '.join(b['seq'])}")
    if not cnt:
        print(f"  {combined} never needs more flights, map-hint flights or local steps than {', '.join(others)}")


if __name__ == "__main__" and os.environ.get("O237_WORSE"):
    a = os.environ["O237_WORSE"].split(",")
    worse(sys.argv[1], a[0], a[1:])
