# CHECK-verdance-signal_heights-restored

Verdance, Signal Heights (site 8), **restored**. Snapshot `c11b84d9`, headless, no seed.
SIMULATED: woken free (`HubPurpose.wake(free)`), Workbench / Locker / Bot Bay built free (`FarYard.build`),
level 5, prefab state 5 / 1.0; wallet 1e7 / 1e6; a Scoopie + Haul Bug spawned with `SphereCrew.spawn`.
Coordinates are pad-centred (site-local z + 6.5). Result: **pass**, no new fault.

## Command
`godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=8 --chk-state=restored --chk-track` (`check_probe.log`)

(faryard-reach for site 8 already passed in CHECK-verdance-signal_heights-sleeping/-reloaded; not rerun.)

## Results
| Thing | Where | Result |
|---|---|---|
| Rocket E | (0, 0), r 6.5 | 7/7 (1 start not open ground) |
| Locker | E (6.9, 6.7) | 6/6 (from +x its own body) |
| Bot Bay | E (6.0, 14.1) | 7/7 (from +x its own back wall) |
| Bin | (-8.0, 5.2) | 7/7 |
| Workbench | model (-8.0, 14.0) | 8/8 |
| Pad | | 6/8. 135 deg: the Locker on the straight line (stopped at (8.64, 7.85)). 315 deg: the yard name sign's right post (-1.83, -2.57), 3.6 m out. The same layout stops as at Signal Heights reloaded, Bus Depot and Fairground restored; not faults. |
| Signal Mast | foot (-18.8, -35.5), 40.2 m out, 28.6 m tall | woken: no E entry (correct) |
| Lane, 150 game s at x4 | | 1 hex worked, 4 bales sold (24 cubes). 0 samples in an obstacle circle, 0 stalls. Closest passes: Haul Bug to the rocket 6.3 m, to the bench 2.9 m; Scoopie to the bench 1.8 m. |

Known #98 fault seen in the obstacle list, with no effect in this run: the crew's circles (`circle` lines)
hold nothing for the Workbench at (-8.0, 14.0) or the Locker at (6.9, 6.7) (only a 0.21 m yard post
nearby). That is the Gantry Works live fault (machines built through `FarYard.build` are blocked while
still flat). No robot came within 1.8 m of either here. Not re-reported.
