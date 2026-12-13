# CHECK-verdance-fairground-sleeping

Verdance, Fairground (site 2), **asleep**: Lumi lands by rocket and nothing is woken. The yard is traced
unbuilt, then with its three machines built free (SIMULATED). Snapshot `c11b84d9`, headless, no seed.
Coordinates are pad-centred (site-local z + 6.5).

Result: Lumi's side passes. **Fault found in the robots' lane:** a Haul Bug drives straight through the
far yard's Bot Bay on its way to bales east of the yard. There is an isolated GUT regression that fails
at c11b84d9.

## Commands
- `godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip --chk-site=2 --chk-state=sleeping` (`check_probe.log`, also `check_probe_run1.log`)
- `... -- --fresh --orbit --no-intro --hop-skip --chk-site=2 --chk-state=sleeping --chk-lane-only --chk-track --chk-lane=110` (`track.log`: the yard's circles and the Haul Bug's track every 0.5 game s)
- `godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=2 --hop-skip --faryard-reach --faryard-reach-quit` (`faryard_reach.log`): PASS
- `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_claude_check_fairground_sleeping.gd -gexit`: 1/2 pass. The fault test fails by design; the control passes.

## Lumi's side (pass)
| Thing | Unbuilt | Built |
|---|---|---|
| Bin (-8.0, 5.2) | 8/8 | 8/8 |
| Workbench spot / model | 8/8 (`Build here: Workbench (150 cubes)`) | 8/8 |
| Locker E (6.9, 6.7) | 8/8 | 6/6 (from +x its own body) |
| Bot Bay E (5.8, 14.1) | 8/8 | 7/7 (from +x its own back wall) |
| Rocket E | 8/8 | 8/8 |
| Pad | 7/7, against the ship | 7/7 |
| Big Wheel | foot (14.4, -46.4), 48.6 m out; its E spot is drawn only when Lumi is in the hub's frame. Asleep prompt `Big Wheel: asleep. Clean hexes here to wake the Big Wheel: 0 / 4` | same |

## The fault: a Haul Bug through the Bot Bay
The yard's Bot Bay is three crew circles: its back at (8.94, 14.09) r 1.52 and its sides at
(8.19, 12.80) and (8.19, 15.39), r 0.97. The Haul Bug rests at about (-3.4, 6.8) after a sale. Its next
bales lay east of the yard, with the crew's goal at the cell centre (15.55, 17.06). It drives a straight line
through the bay, with avoid_static on and path 1 point:
- track.log t 65-70: (4.95, 12.86) -> (6.52, 14.07) -> (8.45, 14.65) -> (10.33, 15.32). Its centre is 0.74 m from the back circle's centre (0.49 r).
- t 93.5-99: the same line, (8.63, 14.72), inside the `BotBay_2/BayBack` collider.
- check_probe.log runs: t 43.0 at (7.75, 13.15) inside `BaySide`, and t 71.0 / 99.5 at 0.59-0.61 r.

That is 3 trips of 3 in each of the three runs. By the game's own `--bot-motion` rule (centre within
0.7 r = "inside the box") these are deep, not grazes. At Signal Heights (asleep, same yard layout) the
bales lay west and the lane stayed clear, so the trigger is bales lying behind the bay as seen from the scale.

**Isolated regression:** `tests/test_claude_check_fairground_sleeping.gd`.
- Setup: one `SphereBot` set up as a Haul Bug (`SphereRobotKinds.apply`, 3.6 m/s), the 37 circles the crew had round that yard, the same start and goal, stepped at 60 fps.
- Result: the deepest point is 0.49 r at (8.79, 13.36). Stepping at 2x, 4x and 8x gives 0.49, 0.49 and 0.41 r. So it is not the probe's time scale.
- Control: a goal at (16, 2) clear of the bay, 6.59 r.

Cause, a guess not verified: the bay is approached head-on through its open front. The near-bot's soft keep-right
avoidance (`SphereBot.step`, 4 m look-ahead) holds a side for the nearest circle and does not get out
of the overlapping back and side circles before it is through.

Other lane numbers: 1 hex worked, 4 bales sold, no 10 s stalls. A Scoopie scooping by a 0.18 m street
post stands inside its circle once (avoid_static off while working, by design).
Probe artifact fixed on the way: none for this site.
