import json,glob,statistics as st,sys
def q(v,p): v=sorted(v); return v[min(len(v)-1,int(p*len(v)))]
for tag in ['base','fix']:
    rows=[]
    for f in sorted(glob.glob('/tmp/o193m/%s_*.json'%tag)): rows+=json.load(open(f))['rows']
    bad=[r for r in rows if r['ok']!='ok']
    rec=[r['recovery_s'] for r in rows]; orph=[r['orphan_duck_s'] for r in rows]; und=[r['under_duck_s'] for r in rows]
    print('##',tag,'rows',len(rows),'not ok',len(bad))
    print(' recovery after last event: median %.2f p90 %.2f p99 %.2f max %.2f'%(st.median(rec),q(rec,.9),q(rec,.99),max(rec)))
    print(' orphan duck (no line, world running, music held down): rows>0.1s %d, median-of-those %.2f, max %.2f, total %.1f s'%(sum(1 for x in orph if x>0.1), st.median([x for x in orph if x>0.1] or [0]), max(orph), sum(orph)))
    print(' under duck (line on screen, no duck): rows>0.05s %d max %.3f'%(sum(1 for x in und if x>0.05),max(und)))
    print(' final dev max %.3f dB, over-loud max %.3f dB, song over cap max %.3f dB, radio on/expected %d/%d'%(max(r['final_dev_db'] for r in rows),max(r['max_over_db'] for r in rows),max(r['song_over_db'] for r in rows),sum(r['radio_on'] for r in rows),sum(r['radio_expect'] for r in rows)))
    # rows where a W line is cut (W- after W+)
    cut=[r for r in rows if 'W+' in r['events'] and 'W-' in r['events'].split('W+',1)[1]]
    print(' cut-line rows %d: recovery median %.2f p90 %.2f max %.2f'%(len(cut),st.median([r['recovery_s'] for r in cut]),q([r['recovery_s'] for r in cut],.9),max(r['recovery_s'] for r in cut)))
    nw=[r for r in rows if 'W' not in r['events']]
    print(' no-WREN rows %d: recovery max %.2f'%(len(nw),max(r['recovery_s'] for r in nw)))
    for ev in ['W+ W-','W+ P+ P-','W+ P+ W- P-','R+ E+ E-','E+ R+ E-','R+ E+ W+ P+ P- W- E-','W+ E+ W+ E-','W- W+ W-','W+ W+ W-']:
        m=[r for r in rows if r['events']==ev]
        for r in m: print('  %-26s rec %.2f orphan %.2f under %.3f final %.3f radio %s %s'%(ev,r['recovery_s'],r['orphan_duck_s'],r['under_duck_s'],r['final_dev_db'],r['radio_on'],r['ok']))
