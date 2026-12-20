"""O221: break-even table from the `[o221] row` lines of tests/test_opus_221.gd.
python3 -I tools/opus/o221/breakeven.py /tmp/o221_test.log
For each planet / tread / daylight, the first-visit ride time over every yard (home pad to each
pad, one ride each, boost held, the game's thermostat) per loadout, and the seconds saved per
1000 coins for each next purchase (production prices printed by test_prices)."""
import json, sys

rows = [json.loads(l.split('[o221] row ', 1)[1]) for l in open(sys.argv[1]) if '[o221] row ' in l]
prices = [json.loads(l.split('[o221] prices ', 1)[1]) for l in open(sys.argv[1]) if '[o221] prices ' in l][0]
SLED = [0] + [sum(prices['hover_sled'][:i]) for i in (1, 2, 3)]


def prot(module, lv):
    p = prices.get(module, [0, 0])
    return sum(p[:lv])


def get(pid, tread, day, lv, mode, pol='hold'):
    for r in rows:
        if (r['planet'], r['tread'], r['day'], r['level'], r['mode'], r['policy']) == (pid, tread, day, lv, mode, pol):
            return r
    return None


for pid in ['ochre', 'anvil', 'rime', 'verdance']:
    for tread in [0, 10]:
        for day in [1.0, 0.0]:
            base = get(pid, tread, day, 0, 'walk')
            if base is None:
                continue
            module = base['module']
            lvls = [0, 1, 2] if module else [0]
            print(f"\n### {pid} tread {tread} {'noon' if day == 1.0 else 'night'} ({base['yards']} yards, module {module or 'none'})")
            print('| loadout | cost | sum s | resets | vs walk L0 s | s saved / 1000 coins |')
            print('|---|---|---|---|---|---|')
            for lv in lvls:
                for tier in range(4):
                    mode = 'walk' if tier == 0 else f'sled{tier}'
                    r = get(pid, tread, day, lv, mode)
                    cost = SLED[tier] + prot(module, lv)
                    saved = base['sum_t'] - r['sum_t']
                    per = f"{saved / cost * 1000:.1f}" if cost else '-'
                    print(f"| {mode}{' +' + module[:6] + str(lv) if module else ''} | {cost:.0f} | {r['sum_t']:.0f} | {r['sum_resets']} | {saved:.0f} | {per} |")
            # Marginal steps from walk L0
            steps = []
            if module:
                for lv in (1, 2):
                    a, b = get(pid, tread, day, lv - 1, 'walk'), get(pid, tread, day, lv, 'walk')
                    steps.append((f'{module} {lv} (on foot)', prices[module][lv - 1], a['sum_t'] - b['sum_t']))
                    a, b = get(pid, tread, day, lv - 1, 'sled1'), get(pid, tread, day, lv, 'sled1')
                    steps.append((f'{module} {lv} (on sled1)', prices[module][lv - 1], a['sum_t'] - b['sum_t']))
            for tier in (1, 2, 3):
                a = get(pid, tread, day, 0, 'walk' if tier == 1 else f'sled{tier - 1}')
                b = get(pid, tread, day, 0, f'sled{tier}')
                steps.append((f'sled {tier} (no protection)', prices['hover_sled'][tier - 1], a['sum_t'] - b['sum_t']))
            print('| next purchase | price | s saved over all first rides | s / 1000 coins |')
            print('|---|---|---|---|')
            for n, c, s in sorted(steps, key=lambda x: -x[2] / x[1]):
                print(f'| {n} | {c:.0f} | {s:.0f} | {s / c * 1000:.1f} |')
