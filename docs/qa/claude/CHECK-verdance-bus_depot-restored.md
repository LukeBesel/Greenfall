# CHECK-verdance-bus_depot-restored

Verdance, Bus Depot (site 5, hub order 7, off the main route), **restored**. Snapshot `c11b84d9`, headless, no seed.
SIMULATED: woken free (`HubPurpose.wake(5, true)`), Workbench / Locker / Bot Bay built free, level 5,
prefab state 5 / 1.0; wallet 1e7 / 1e6; a Scoopie + Haul Bug spawned with `SphereCrew.spawn`.
Result: **pass**, no game fault found. Coordinates are pad-centred (site-local z + 6.5).

## Commands
- `godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=5 --chk-state=restored` (`check_probe.log`)
- `godot --headless --path . -- --fresh --orbit --no-intro --hub-wake=5 --orbit-hop=5 --hop-skip --faryard-reach --faryard-reach-quit` (`faryard_reach.log`): PASS
- `godot --headless --path . -- --fresh --orbit --no-intro --hop-skip --hub-wake=5 --walk-stations=5 --time-scale=4 --crew-debug` (`walk_stations.log`)
- the pad stop: `... check_probe.gd -- ... --chk-site=5 --chk-state=spot "--chk-spot=-1.75,-2.45;-1.80,-2.35;-6.65,-2.45" --chk-spot-r=0.15` (`spot_hull.log`, also `spot*.log`)

## Results
| Thing | Where | Result |
|---|---|---|
| Bin | (-8.0, 5.2) | 7/7 walk-ins (1 start not open ground) |
| Workbench (free at a woken base) | model (-8.0, 14.0) | 7/7 |
| Locker | E (6.9, 6.7) | 6/6 (from +x its own body) |
| Bot Bay | E (6.0, 14.1) | 7/7 (from +x its own back wall) |
| Rocket E | (0, 0), r 6.5 | 7/7, prompt `Rocket: choose where to fly` |
| Pad | | 5/7 reach the ship. From 135 deg the Locker stands on the straight line (stopped 11.7 m out). From 315 deg Lumi stops at 3.6 m on the yard name sign's right post, see below |
| Landmark (Last Bus) | foot (22.4, -32.0), 39 m from the pad | woken: no E (correct), foot on open ground |
| Lane (150 game s, x4) | | 1 hex worked, 4 bales sold (24 cubes). 0 samples inside a building, 0 stalls. Haul Bug idle "no bales" 97/150 |
| walk-stations=5 on the woken base | | 16 PASS, 1 FAIL: "the Workbench is built for its price". **Tool artifact**: a woken base already has its bench (`FarYard.is_built`, far_yard.gd:98-99), so `build()` returns false. walk_stations assumes a sleeping base. |

The name-sign post: on every kit far yard (same at Signal Heights, `spot_dressing_site8.log`), the yard name
sign stands on the back edge (dressing z -(YARD_HALF+0.45)). Its right post (a 0.11 m cylinder collider,
`Dressing/Ruin/Props` asleep, `Dressing/Future/Props` restored) is at (-1.75, -2.45), 3.0 m from the
rocket pad centre. The pad (site z -6.5) is only 2.45 m inside that edge. The parked ship's hull along
that bearing ends at 0.9-2.2 m (heights 0.25-1.75 m), so post and hull do not overlap. There is a gap of
about 0.8 m between them. Not a fault. Note it if the rocket gets bigger or the pad moves back.
