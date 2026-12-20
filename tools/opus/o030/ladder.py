#!/usr/bin/env python3
"""O030: escalating completion rewards with and without stacking (model on the real data tables).

Reads data/hub.json, data/planets.json, data/homeward.json, data/parts.json, data/cradle.json,
data/patch.json, data/upgrades.json from the repo given by --repo (default: cwd). Formulas mirror
production code at 6762a034 and are cross-checked by tests/test_opus_030.gd (its "[o030]" lines):
  Hub.far_cost(n)     = nice(base * growth^n), cost_override["4"]
  Hub.trade_mult()    = sell_growth^far_restored / pace          (active globe only)
  finder find         = 2 * (1 + min(5, far_restored)) Parts      (sphere_crew.gd)
  HexSalvage.per_hex  = parts + per_hub * hubs_woken              (Lumi first clears only)
  Heirloom            = 1 + per_level * level, product across Heirlooms (CradleMode.heirloom_mult)
Prints three sections: A economy (cubes), B Parts, C travel time. Travel and money are separate.
"""
import json, math, random, statistics, sys, os

repo = sys.argv[sys.argv.index("--repo") + 1] if "--repo" in sys.argv else "."
J = lambda p: json.load(open(os.path.join(repo, "data", p)))
hub = J("hub.json")["far_hub"]
planets = J("planets.json")
home = J("homeward.json")
salv = J("parts.json")["hex_salvage"]
PL = ["verdance", "ochre", "tidewell", "rime", "anvil"]
COUNTED = {"verdance": 8864, "ochre": 5499, "tidewell": 10239, "rime": 12924, "anvil": 17666}  # O023 real-game counts
ARRIVAL = {p["id"]: p.get("arrival", {}) for p in home["planets"]}


def nice(v):
    if v < 100.0:
        return round(v)
    mag = 10 ** (math.floor(math.log10(v) + 1e-6) - 1)
    return round(v / mag) * mag


def far_cost(n):
    ov = hub.get("cost_override", {}).get(str(n))
    if ov:
        return dict(ov)
    return {k: nice(b * hub["cost_growth"].get(k, 1.0) ** max(n, 0)) for k, b in hub["cost_base"].items()}


G, PACE = hub["sell_growth"], hub["pace"]
H = {p: len(planets[p]["hubs"]) for p in PL}
trade = lambda n: G ** n / PACE
fmt = lambda v: f"{v:.3g}"

print("== A. Economy (cubes). Price of each far-hub wake in base sales (1-cube bales sold at the multiplier in force)")
print("Scenario ACTUAL: multiplicative per hub, resets on every planet (Hub.trade_mult has no planet input)")
print("Scenario CARRY : hypothetical - far hubs of earlier planets keep multiplying (cross-planet stacking)")
print("Scenario ADD   : hypothetical - additive (1 + (G-1) n) / pace per planet")
print(f"{'planet':9} {'far':>3} {'top x ACTUAL':>13} {'first/last ACTUAL':>19} {'top x CARRY':>12} {'first/last CARRY':>19} {'last ADD':>10}")
carried = 0
for p in PL:
    far = H[p] - 1
    act = [far_cost(n)["cubes"] / trade(n) for n in range(far)]
    car = [far_cost(n)["cubes"] / trade(carried + n) for n in range(far)]
    add = [far_cost(n)["cubes"] / ((1 + (G - 1) * n) / PACE) for n in range(far)]
    print(f"{p:9} {far:>3} {fmt(trade(far)):>13} {fmt(act[0]) + ' / ' + fmt(act[-1]):>19} {fmt(trade(carried + far)):>12} {fmt(car[0]) + ' / ' + fmt(car[-1]):>19} {fmt(add[-1]):>10}")
    carried += far

print("\nFixed-size completion rewards against the local ladder (share of that planet's whole wake bill):")
for p in PL:
    gifts = [h.get("gift") or {} for h in planets[p]["hubs"]]
    gc = sum(g.get("cubes", 0) for g in gifts)
    bill = sum(far_cost(n)["cubes"] for n in range(H[p] - 1))
    print(f"  {p:9} gifts {gc:>8.0f} cubes = {100 * gc / bill:6.3f}% of {fmt(bill)}; hex bonus 20 + 0.25/vol stays flat while sales reach x{fmt(trade(H[p] - 1))}")

cradle = J("cradle.json")["heirlooms"]
te = next(h for h in cradle if h["id"] == "traders_eye")
print("\nHeirloom picks (one per later planet at 100%, Homeward.store_current; 4 in the campaign):")
for picks in range(5):
    print(f"  {picks} picks in Trader's Eye: every later sale x{1 + te['per_level'] * picks:.2f} (bounded, applies on every world incl. returns)")

print("\n== B. Parts. Price 30 x 1.4^n vs the two Parts rewards that grow with completion")
print(f"{'planet':9} {'far':>3} {'parts bill':>10} {'gifts':>6} {'kit':>5} {'Lumi clears needed':>18} {'% counted':>9} {'finder finds':>12} {'worst hub p':>11}")
for p in PL:
    far = H[p] - 1
    bill = sum(far_cost(n)["parts"] for n in range(far))
    gp = sum((h.get("gift") or {}).get("parts", 0) for h in planets[p]["hubs"])
    kit = ARRIVAL.get(p, {}).get("parts", 0)
    lumi = sum(far_cost(n)["parts"] / (salv["parts"] + salv["per_hub"] * n) for n in range(far))
    finds = sum(far_cost(n)["parts"] / (2 * (1 + min(5, n))) for n in range(far))
    print(f"{p:9} {far:>3} {bill:>10.0f} {gp:>6.0f} {kit:>5.0f} {lumi:>18.0f} {100 * lumi / COUNTED[p]:>8.1f}% {finds:>12.0f} {far_cost(far - 1)['parts']:>11.0f}")
alt = {p: sum(far_cost(n)["parts"] / (2 * (1 + n)) for n in range(H[p] - 1)) for p in PL}
print("  Finder finds if the min(5, far) cap is lifted (proposed diff): " + ", ".join(f"{p} {alt[p]:.0f}" for p in PL))
print("  (gifts arrive one hub late: each hub's gift pays after its own wake, so it cannot fund that wake)")

print("\n== C. Travel time (separate from money)")
v0 = J("patch.json")["stats"]["move_speed"]
up = next(u for u in J("upgrades.json")["upgrades"] if u["id"] == "tread_speed")
st = next(h for h in cradle if h["id"] == "swift_treads")
print(f"  Walk {v0} m/s; Tread Speed upgrade +{up['amount']:.0%}/level (per world save, max {up['max_level']});"
      f" Swift Treads Heirloom +{st['per_level']:.0%}/level (profile, max {st['max']}) = picks only completion reward that cuts travel")
for picks in range(5):
    print(f"    {picks} picks in Swift Treads: walk time x{1 / (1 + st['per_level'] * picks):.3f}")
HOP_S = 9.6  # planet/sites/hub_hop.gd header: spool + legs + fades + land, distance-independent
print(f"  Hub hop {HOP_S} s whatever the distance; every woken hub is a hop node. Model: H sites uniform on the")
print("  sphere (real positions are generated at runtime), target = random point; trip = min(walk from current")
print("  node, hop to nearest woken node + walk). 400 site layouts x 400 targets per row; median / p90 seconds.")
rng = random.Random(30)


def rp():
    z = rng.uniform(-1, 1); t = rng.uniform(0, 2 * math.pi); r = math.sqrt(1 - z * z)
    return (r * math.cos(t), r * math.sin(t), z)


def gc(a, b, R):
    return R * math.acos(max(-1.0, min(1.0, a[0] * b[0] + a[1] * b[1] + a[2] * b[2])))


print(f"{'planet':9} {'R m':>5} {'woken':>5} {'median s':>8} {'p90 s':>7} {'median 4 picks':>14}")
for p in PL:
    f = planets[p].get("globe", {}).get("frequency", 128)
    R = math.sqrt(2.598076 * 100 * (10 * f * f + 2) / (4 * math.pi))
    for woken in sorted({0, 2, (H[p] - 1) // 2, H[p] - 1}):
        times, fast = [], []
        for _ in range(400):
            sites = [rp() for _ in range(H[p])]
            nodes = sites[: woken + 1]
            for _ in range(400):
                t = rp()
                walk = gc(nodes[0], t, R)
                best = min(gc(n, t, R) for n in nodes)
                times.append(min(walk, (HOP_S * v0 if woken else walk) + best) / v0)
                v4 = v0 * 1.2  # four picks in Swift Treads; the hop itself does not speed up
                fast.append(min(walk / v4, HOP_S + best / v4) if woken else walk / v4)
        times.sort()
        med, p90 = statistics.median(times), times[int(0.9 * len(times))]
        print(f"{p:9} {R:>5.0f} {woken:>5} {med:>8.0f} {p90:>7.0f} {statistics.median(fast):>14.0f}")
