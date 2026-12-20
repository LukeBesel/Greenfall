import json,sys,collections,os
root=sys.argv[1]
def walk(o,path,out):
    if isinstance(o,dict):
        if 'id' in o and isinstance(o['id'],str):
            out.append((path,o['id']))
        for k,v in o.items(): walk(v,path+'/'+k,out)
    elif isinstance(o,list):
        for v in o: walk(v,path+'[]',out)
files=['glim.json','designs.json','style_parts.json','robot_parts.json','ship_style.json','base_looks.json','events.json','treasures.json','decor.json','junk_looks.json','world_looks.json','robots.json','planet_looks.json']
allids=collections.defaultdict(set)
for f in files:
    p=os.path.join(root,'data',f)
    try: d=json.load(open(p))
    except Exception as e: print('skip',f,e); continue
    out=[]; walk(d,f,out)
    c=collections.Counter(out)
    for (path,i),n in c.items():
        if n>1: print('INTRA-DUP',path,i,n)
    for path,i in out: allids[i].add(path)
for i,ps in sorted(allids.items()):
    if len(ps)>1: print('CROSS',i,sorted(ps))
