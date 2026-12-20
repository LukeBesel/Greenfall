"""Summarize X022 logs: python3 -I summarize.py logs/*.txt"""
import json, sys
print("| run | robots | rule | step s | cells cleaned 90 min (all) | in six discs | discs last 15 min /min | idle cleaner robot-min | idle hauler robot-min | idle robot-min last 30 min (c/h) | relocations | first at min | ride robot-min | reload lost/added/dup, hubs equal | CPU s |")
print("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
for p in sys.argv[1:]:
    tag = p.split('/')[-1].replace('.txt', '')
    o = None; cpu = ''
    for l in open(p):
        if l.startswith('[x022] '):
            o = json.loads(l[7:])
        elif l.startswith('cpu_user_s'):
            cpu = l.split()[1]
    if not o:
        print(f"| {tag} | (no result) |"); continue
    r = o['reload']; im = o['idle_robot_min']; il = o['idle_robot_min_last30']
    print(f"| {tag} | {o['size']} | {'on' if o['rule'] else 'off'} | {o['step']} | {o['net_all']} | {o['net']} | {o['last15_per_min']:.2f} | {im['clean']:.0f} | {im['haul']:.0f} | {il['clean']:.0f} / {il['haul']:.0f} | {o['relocations']} | {o['first_reloc_min']:.1f} | {o['ride_robot_min']:.0f} | {r['lost']}/{r['added']}/{r['dup']}, {r['hubs_equal']} | {cpu} |")
for p in sys.argv[1:]:
    for l in open(p):
        if l.startswith('[x022] '):
            o = json.loads(l[7:])
            print(p.split('/')[-1], 'by_base', o['by_base'], 'idle_curve [min, idle robots, relocations]', o['idle_curve'])
            print('   base_rows [cleaners, cells, idle_s, why, region, dirty_end, dist_m]', [b[:3] + b[4:] for b in o['base_rows']])
            print('   end hubs', o['reload']['hubs'])
