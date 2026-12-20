import json, glob, os, statistics as st
from collections import defaultdict
def load(d, names):
    out = defaultdict(list)
    for n in names:
        f = f"{d}/{n}.log"
        if not os.path.exists(f): continue
        for l in open(f):
            if l.startswith("[o027] {"):
                r = json.loads(l[7:]); out[(n, r["keep"], r["C"], r["H"])].append(r)
    return out
names = ["d2_o5","d2_v0b","d2_r3","d1s_v1"]
B = load("/tmp/o027/base", names)
P = load("/tmp/o027/p2", names); P.update(load("/tmp/o027/p1", ["d1s_v1"]))
C = load("/tmp/o027c/bench", names)
m = lambda rs,k: st.median([r[k] for r in rs])
cl = lambda rs: st.median([r["dirty0"]-r["dirty_left"] for r in rs])
print("| run | keep | C:H | n | hauled/min base / D1+D2 / combined | haul m per bale | end backlog | wait p90 s | cells cleaned | stranded bales | strip cells past limit | conservation err max |")
print("|---|---|---|---|---|---|---|---|---|---|---|---|")
for k in sorted(C):
    b,p,c = B.get(k),P.get(k),C[k]
    def tri(key, f="{:.1f}", fn=None):
        g = (lambda rs: fn(rs)) if fn else (lambda rs: m(rs,key))
        return " / ".join(f.format(g(x)) if x else "-" for x in (b,p,c))
    err = max(abs(r["conservation_err"]) for r in c)
    print(f"| {k[0]} | {k[1]:g} | {k[2]}:{k[3]} | {len(c)} | {tri('bales_per_min')} | {tri('haul_m_per_bale','{:.0f}')} | {tri('waiting_end','{:.0f}')} | {tri('wait_p90_s','{:.0f}')} | {tri(None,'{:.0f}',cl)} | {tri('stranded_end','{:.0f}')} | {tri('strip_cleaned_past_limit','{:.0f}')} | {err:.1e} |")
# identical-row check combined vs D1+D2
same = sum(1 for k in C if P.get(k) and all(json.dumps({x:y for x,y in a.items() if x!='wall_ms' and x!='sha'},sort_keys=True)==json.dumps({x:y for x,y in bb.items() if x!='wall_ms' and x!='sha'},sort_keys=True) for a,bb in zip(C[k],P[k])))
print(f"\nconfigs identical to D1+D2 (all fields but wall_ms): {same}/{len([k for k in C if P.get(k)])}")
for k in C:
    if P.get(k):
        diff=[x for x in C[k][0] if x not in('wall_ms','sha','series') and C[k][0][x]!=P[k][0].get(x)]
        if diff: print(k, diff[:8])
