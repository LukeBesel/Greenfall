# CHECK-verdance-bus_depot-reloaded

Verdance, Bus Depot (site 5), **reloaded**. The base is restored, saved with `--save-dir`, and then loaded
by Continue in a new process. Snapshot `c11b84d9`, headless, no seed. Coordinates are pad-centred
(site-local z + 6.5).

Result: **the save and Continue pass.** The lane still shows the parked-rocket fault from
CHECK-verdance-bus_depot-sleeping (the Haul Bug crosses the pad through the ship). No new fault.

## Commands
1. `godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=5 --chk-state=reloaded --chk-phase=save --save-dir=cb_chk_bd` (`save.log`)
2. `godot --headless --path . -s res://tools/claude/check_probe.gd -- --orbit --no-intro --chk-site=5 --chk-state=reloaded --chk-phase=load --save-dir=cb_chk_bd --chk-track` (`load.log`)

SIMULATED: wake free, machines free, level 5 / state 5, wallet 1e7 / 1e6. A Scoopie and a Haul Bug of
this base were spawned 20 s before the save, and another pair for the lane after the load.

## Results
| | Saved | After Continue |
|---|---|---|
| Lumi | (-2.12, -2.98) | (-2.12, -2.98), near hub 5 |
| Woken / level / Workbench, Locker, Bot Bay | true / 5 / built | true / 5 / built |
| Robots of this base | 2 | 2 |
| Cubes / parts | 10 000 000 / 1 000 250 | identical |
| Walk-ins (rocket, Locker, Bay, bin, bench, pad) | 7/7, 6/6, 7/7, 7/7, 7/7, 5/7 | the same |

The two pad misses are the same in both runs, and they are the usual layout stops: the Locker / Thrive prop on
the 135 deg line, the name-sign post at (-1.83, -2.57) on the 315 deg line. The Last Bus is woken and has no E (correct).

Lane after the load (150 game s, x4): 3 hexes worked, 9 bales sold (54 cubes). 0 samples in an obstacle
circle, 0 stalls.

## Obstacle map after Continue
- The Workbench now has a circle, (-8.00, 14.00) r 0.96, and so does the Locker, (8.49, 6.70) r 0.75. Before the reload neither had one (the #98 Gantry Works live fault).
- This bears out that fault's note that a load puts the machines back on the map.

## Parked-rocket fault survives the reload
- Nothing on the pad is in the crew's circles. The Haul Bug crossed the pad at 1.34, 1.33, 0.98 and 1.46 m from the pad centre (t 18.0, 23.5, 24.0, 45.0).
- That is inside the ship hull's reach (0.9-2.2 m). Closest pass to the rocket: 1.0 m.
- Cause and regression: `tests/test_claude_check_bus_depot_sleeping.gd` on `ext/claude-check-verdance-bus_depot-sleeping`.
