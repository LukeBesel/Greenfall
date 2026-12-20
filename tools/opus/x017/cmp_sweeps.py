import re,sys,statistics as st
runs={}
for tag in ["pat1","pat2","pat3","base1","base2","base3"]:
    t=open(f"" + sys.argv[1] + f"/sweep_{tag}.txt").read()
    d={}
    for m in re.finditer(r'hash d([\d.]+)-base n=(\d+) after_steady=(\d+) after_bursts=(\d+)',t):
        d[(m[1],int(m[2]),'hash')]=(m[3],m[4])
    for m in re.finditer(r'clone-d([\d.]+)-base n=(\d+) .*?tick_us med=(\d+) p99=(\d+) max=(\d+).*?"search_us": (\d+), "wants": (\d+)',t):
        d[(m[1],int(m[2]),'steady')]=tuple(int(x) for x in m.groups()[2:])
    for m in re.finditer(r'burst-d([\d.]+)-base n=(\d+) k=(\d+) tick_us max=(\d+) sum3=(\d+) searches sum3=(\d+) search_us=(\d+) wants sum3=(\d+)',t):
        key=(m[1],int(m[2]),'burst',int(m[3]))
        while key in d: key=key+('x',)
        d[key]=tuple(int(x) for x in m.groups()[3:])
    runs[tag]=d
keys=sorted(runs['base1'].keys(),key=str)
# hashes
same=all(runs[r][k]==runs['base1'][k] for r in runs for k in keys if k[2]=='hash')
print("hash rows", sum(1 for k in keys if k[2]=='hash'), "all identical across 6 runs:", same)
for k in keys:
    if k[2]=='hash':
        vals={r:runs[r].get(k) for r in runs}
        if len(set(vals.values()))>1: print("DIFF",k,vals)
print("steady: density n | search_us total med base -> pat (%) | tick p99 med base -> pat | wants equal")
tb=tp=0
for k in keys:
    if k[2]!='steady': continue
    b=[runs[r][k] for r in ['base1','base2','base3']]; p=[runs[r][k] for r in ['pat1','pat2','pat3']]
    bs=st.median(x[3] for x in b); ps=st.median(x[3] for x in p); tb+=bs; tp+=ps
    print(k[0],k[1],"|",bs,"->",ps,"(%+.0f%%)"%(100*(ps-bs)/bs),"| p99",st.median(x[1] for x in b),"->",st.median(x[1] for x in p),"| med",st.median(x[0] for x in b),"->",st.median(x[0] for x in p),"| wants",{x[4] for x in b}=={x[4] for x in p}, b[0][4])
print("steady search_us sum of medians",tb,"->",tp,"(%+.1f%%)"%(100*(tp-tb)/tb))
bb=bp=0
print("bursts: key | search_us med base->pat | worst tick med | wants")
for k in keys:
    if k[2]!='burst': continue
    b=[runs[r][k] for r in ['base1','base2','base3'] if k in runs[r]]; p=[runs[r][k] for r in ['pat1','pat2','pat3'] if k in runs[r]]
    bs=st.median(x[3] for x in b); ps=st.median(x[3] for x in p); bb+=bs; bp+=ps
    print(k,"|",bs,"->",ps,"| tick",st.median(x[0] for x in b),"->",st.median(x[0] for x in p),"| wants",[x[4] for x in b],[x[4] for x in p])
print("burst search_us sum of medians",bb,"->",bp,"(%+.1f%%)"%(100*(bp-bb)/bb))
