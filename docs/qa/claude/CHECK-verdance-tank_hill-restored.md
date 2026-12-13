# CHECK-verdance-tank_hill-restored

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Tank Hill (site 3), restored: the base woken and
set to level 5. Headless. No game files changed.

**Result: pass, apart from two faults already on #98:**

- the bus shelter roof the camera rests on behind the console (CHECK-verdance-tank_hill-live);
- the level-4+ Thrive planter on the Bot Bay's E point (CHECK-verdance-crane_court-restored).

Neither changes at level 5. No new fault, so there is no new regression.

## Command

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=3 --hop-skip --check-state=restored --time-scale=4 --check-robots=240
```

No seed flag (default world). Logs are in `CHECK-verdance-tank_hill-restored_logs/`. The probe is
the one from `ext/claude-check-verdance-crane_court-reloaded`. The robot lane ran for 240 game s
here, twice the usual 120. `--faryard-reach` for this base gave PASS in CHECK-verdance-tank_hill-
sleeping, on the same snapshot.

SIMULATED:

- the chain was filled, and its robot step was met by a spawned Scoopie;
- the base was woken with `HubPurpose.wake` (toast "Hill Tank is awake ... +300 Parts");
- the level was set to 5;
- a Haul Bug was spawned.

## Result

| Station | Reach | Prompt / use | Camera |
|---|---|---|---|
| bin | solid (its own BinBody); open ground 1.5 m off | none (by design) | clear |
| Workbench (built) | open, leads out | `near_bench()` true at 1.7 m | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay (built) | solid: Thrive planter cyl at (5.2, 7.8) (known); open ground 1.5 m off | "E   open the Bot Bay" | clear |
| wake console | "building": inside the base character's keep-off square (note); open ground 1.5 m off | none once woken (by design) | bus shelter roof (known) |
| rocket pad | open, leads out | "Rocket: choose where to fly" | clear |

- **Console camera.** The numbers match the sleeping and live checks. The eye rests at
  (24.46, -31.11), 3.16 m up, and the line from the eye to Lumi's chest passes through
  `Furniture/Furniture_0_-1` 0.24 of the way along.
- **Robot lane, 240 game s.** The Scoopie made 9 bales from 109.5 junk. The Haul Bug hauled 8 and
  was fetching the 9th when time ran out. The crew earned +47.90 cubes, with 0 s stalled and 0
  unstucks, and one hex was cleaned.
