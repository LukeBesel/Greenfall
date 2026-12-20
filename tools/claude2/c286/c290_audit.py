#!/usr/bin/env python3
"""C290 (Claude 2): Parts price of every mandatory Verdance chain step (data/objectives.json) from shipped data.
Run from the repo root: python3 -I tools/claude2/c286/c290_audit.py. Prices are read from data; robot/step mapping
follows story/objectives.gd at 6762a034 (bench2 = Bot Bay tier, robot/robot2 = scoopies, haul = haulbug, base2/base3 =
hub levels, glim = Repair Juno, shuttle = camp build, tower2 = Signal Tower Mk II, rocket_tier_2 = Mk II Glide,
hub_wake_N = far hubs restored, Hub.far_cost)."""
import json
def L(f): return json.load(open('data/' + f))
hub, camp, rob, wb, st, rk = L('hub.json'), L('camp.json'), L('robots.json'), L('workbench.json'), L('signal_tower.json'), L('rockets.json')
robots = {x['id']: x for x in rob['types']}
lv = {x['level']: x.get('cost', {}) for x in hub['levels']}
bay = [t for t in wb.get('tiers', []) if t.get('build') == 'bot_bay'][0]
tow = [t.get('cost', {}) for t in st.get('tiers', st.get('levels', []))]
fh = hub['far_hub']
def two(x):  # rounded to two leading digits (Hub.far_cost)
    from math import floor, log10
    if x <= 0: return 0
    p = 10 ** (floor(log10(x)) - 1)
    return round(x / p) * p
far = [two(fh['cost_base']['parts'] * fh['cost_growth']['parts'] ** n) for n in range(3)]
steps = [
    ('glim (Repair Juno)', camp['builds']['glim']['cost'].get('parts', 0)),
    ('bench2 (Bot Bay, net of its 40-Parts grant)', bay['cost'].get('parts', 0) - bay.get('grants', {}).get('parts', 0)),
    ('robot (scoopie)', robots['scoopie'].get('parts', 0)),
    ('robot2 (2nd scoopie, x parts_growth)', round(robots['scoopie'].get('parts', 0) * rob['parts_growth'])),
    ('haul (haulbug)', robots['haulbug'].get('parts', 0)),
    ('base2', lv[2].get('parts', 0)),
    ('shuttle', camp['builds']['shuttle']['cost'].get('parts', 0)),
    ('tower2 (Signal Tower Mk II)', tow[1].get('parts', 0) if len(tow) > 1 else 0),
    ('rocket_tier_2 (Mk II Glide)', rk['tiers'][1]['cost'].get('parts', 0)),
    ('base3', lv[3].get('parts', 0)),
    ('hub_wake_2..4 (far hubs 1-3)', sum(far)),
]
tot = 0
for n, p in steps:
    tot += p
    print('[c290] %-46s %5d  cumulative %5d' % (n, p, tot))
print('[c290] far hub Parts steps:', far)
print('[c290] mandatory Verdance chain Parts total: %d' % tot)
