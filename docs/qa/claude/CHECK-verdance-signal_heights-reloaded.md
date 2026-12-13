# CHECK-verdance-signal_heights-reloaded

Verdance, Signal Heights (site 8), **reloaded**. The base is restored, saved with `--save-dir`, and then
loaded by Continue in a new process. Snapshot `c11b84d9`, headless, no seed. Result: **pass**.
Coordinates are pad-centred (site-local z + 6.5).

## Commands
1. `godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=8 --chk-state=reloaded --chk-phase=save --save-dir=cb_chk_sh` (`save.log`)
2. `godot --headless --path . -s res://tools/claude/check_probe.gd -- --orbit --no-intro --chk-site=8 --chk-state=reloaded --chk-phase=load --save-dir=cb_chk_sh` (`load.log`)

SIMULATED: wake free, machines free, level 5 / state 5, wallet 1e7 / 1e6. A Scoopie and a Haul Bug of
this base were spawned 20 s before the save, and another pair for the lane after the load.

## Results
| | Saved | After Continue |
|---|---|---|
| Lumi | (-2.12, -2.98) | (-2.12, -2.98), near hub 8 |
| Woken / level / Workbench, Locker, Bot Bay | true / 5 / built | true / 5 / built |
| Robots of this base | 2 | 2 |
| Cubes / parts | 10 012 000 / 1 000 000 (the wake's 12 000 gift, once) | identical, the gift is not paid again |
| Walk-ins (rocket, Locker, Bay, bin, bench, pad) | 7/7, 6/6, 7/7, 7/7, 8/8, 6/8 | 7/7, 6/6, 7/7, 7/7, 8/8, 6/8 (the same) |

The two pad misses are the same in both runs, and both are straight lines blocked by something:
- 135 deg: Lumi stops at (8.6, 7.9) on a level-4/5 `Thrive` prop by the Locker corner.
- 315 deg: Lumi stops on the yard name sign's post, 3.0 m from the pad centre (see the Bus Depot check).

Lane after the load (150 game s): 3 hexes worked, 9 bales sold. 0 samples inside a building, 0 stalls.
