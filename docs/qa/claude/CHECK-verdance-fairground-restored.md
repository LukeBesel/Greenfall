# CHECK-verdance-fairground-restored

Verdance, Fairground (site 2), **restored**. Snapshot `c11b84d9`, headless, no seed.
SIMULATED: woken free (`HubPurpose.wake(free)`), Workbench / Locker / Bot Bay built free, level 5, prefab
state 5 / 1.0; wallet 1e7 / 1e6; a Scoopie + Haul Bug spawned with `SphereCrew.spawn`.
Coordinates are pad-centred (site-local z + 6.5).

Result: **Lumi's side passes.** The robots' lane shows the fault already reported for Fairground asleep
(#98, CHECK-verdance-fairground-sleeping: a Haul Bug drives through the far yard's Bot Bay). It happens on
the same leg in the restored state. No new fault.

## Commands
- `godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=2 --chk-state=restored --chk-track` (`check_probe.log`, exit 1 on the lane check)
- `godot --headless --path . -- --fresh --orbit --no-intro --hub-wake=2 --orbit-hop=2 --hop-skip --faryard-reach --faryard-reach-quit` (`faryard_reach.log`): PASS, spots and built

## Results
| Thing | Where | Result |
|---|---|---|
| Rocket E | (0, 0), r 6.5 | 7/7 (1 start not open ground) |
| Locker | E (6.9, 6.7) | 6/6 (from +x its own body) |
| Bot Bay | E (6.0, 14.1) | 7/7 (from +x its own back wall) |
| Bin | (-8.0, 5.2) | 7/7 |
| Workbench (free at a woken base) | model (-8.0, 14.0) | 8/8 |
| Pad | | 5/7 reach the ship. 135 deg: stopped at (8.64, 7.85) on a level-5 `Thrive` prop by the Locker corner. 315 deg: stopped 3.6 m out on the yard name sign's right post (-1.83, -2.57). Both are the same as at Signal Heights reloaded and Bus Depot restored (layout notes there), not faults. |
| Big Wheel | foot (14.4, -46.4), 48.6 m out, 21.4 m tall | woken: no E entry (correct) |
| Lane, 150 game s at x4 | | 1 hex worked, 4 bales sold (24 cubes), no 10 s stalls |

## The known Bot Bay fault, seen again
- t 66.0-66.5 and t 94.5: the Haul Bug drives `to_bale` toward the bale at (16.22, 16.16), with crew goal (15.55, 17.06). That is the same goal as in the sleeping check's regression. It passes through the Bot Bay's circles.
- Deepest point: t 94.5 at (9.05, 14.96), 0.87 m from the back circle's centre (r 1.52, so 0.57 r). It is inside the `BotBay_2/BayBack` and bay StaticBody colliders. Count: 3 grazes, 1 deep.
- `tests/test_claude_check_fairground_sleeping.gd` on `ext/claude-check-verdance-fairground-sleeping` covers it. Not re-reported.

Other lane notes:
- A Scoopie at work stands on a 0.18 m furniture post's circle once, at (23.09, 19.50). avoid_static is off while it works, by design. Seen asleep too.
- The Haul Bug's closest pass to the rocket is 6.5 m. The bales lie east here, so the pad fault from CHECK-verdance-bus_depot-sleeping is not triggered.
