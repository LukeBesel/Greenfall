# CHECK-verdance-fairground-reloaded

Verdance, Fairground (site 2), **reloaded**. The base is restored, saved with `--save-dir`, and then loaded by
Continue in a new process. Snapshot `c11b84d9`, headless, no seed. Coordinates are pad-centred
(site-local z + 6.5). Result: **pass**, no new fault.

## Commands
1. `godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=2 --chk-state=reloaded --chk-phase=save --save-dir=cb_chk_fg` (`save.log`)
2. `godot --headless --path . -s res://tools/claude/check_probe.gd -- --orbit --no-intro --chk-site=2 --chk-state=reloaded --chk-phase=load --save-dir=cb_chk_fg --chk-track` (`load.log`)

SIMULATED: wake free, machines free, level 5 / state 5, wallet 1e7 / 1e6. A Scoopie and a Haul Bug of
this base were spawned 20 s before the save, and another pair for the lane after the load.

## Results
| | Saved | After Continue |
|---|---|---|
| Lumi | (-2.12, -2.98) | (-2.12, -2.98), near hub 2 |
| Woken / level / Workbench, Locker, Bot Bay | true / 5 / built | true / 5 / built |
| Robots of this base | 2 | 2 |
| Cubes / parts | 10 000 000 / 1 000 000 | identical |
| Walk-ins (rocket, Locker, Bay, bin, bench, pad) | 7/7, 6/6, 7/7, 7/7, 8/8, 5/7 | the same |

- The pad misses are the usual layout stops: the Locker corner / Thrive prop on the 135 deg line, the name-sign post at (-1.83, -2.57) on the 315 deg line.
- The Big Wheel is woken and has no E (correct).
- Lane after the load (150 game s, x4): 3 hexes worked, 8 bales sold (54 cubes). 0 samples in an obstacle circle, 0 stalls.
- Closest Haul Bug passes: bench 1.7 m, bin 2.8 m, Locker 3.7 m, rocket 4.8 m, Bot Bay 6.4 m.
- After Continue the Workbench and Locker have obstacle circles: (-8.00, 14.00) r 0.96 and (8.49, 6.70) r 0.75. The same as at Bus Depot reloaded. A load puts them on the map (#98 Gantry Works fault).

**Not proof that the Bot Bay fault is gone.** In this run the Scoopie worked toward the south-east, out to
(35, -7), and no bale lay behind the bay. So the Haul Bug never drove the east leg that goes through the
Bot Bay (CHECK-verdance-fairground-sleeping, and seen again restored). The fault depends on where the bales lie.
`tests/test_claude_check_fairground_sleeping.gd` covers it.
