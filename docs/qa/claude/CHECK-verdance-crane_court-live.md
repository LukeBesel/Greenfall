# CHECK-verdance-crane_court-live

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Crane Court (site 1), live: the chain before the
wake is filled, then the base is woken with a real E at the console (`Interactables.try_use`, the
path the E key takes) and traced during the wake (0.3, 2 and 5 s after the press) and after it.
Headless. No game files changed.

**Result: pass, apart from one fault already on #98** (the billboard leg at the Crane Court
console, CHECK-verdance-crane_court-sleeping). It is still there in the live state. No new fault,
so no new regression; the existing one is `tests/test_claude_check_crane_court_sleeping.gd` on
branch `ext/claude-check-verdance-crane_court-sleeping`.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=1 --hop-skip --check-state=live --time-scale=4
godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=1 --hop-skip --faryard-reach --faryard-reach-quit
```

No seed flag (default world). Logs in `CHECK-verdance-crane_court-live_logs/`. The probe is the
one from `ext/claude-check-verdance-lake_light-restored` (unchanged).

Simulated or forced (labelled SIMULATED in the log):

- the chain was filled with `HubWalk._fill_chain` (builds the Workbench and the Bot Bay);
- the chain's robot step was met by a spawned Scoopie;
- the wake price (600 cubes, 30 parts) was granted with `GameState.add_all`;
- a Haul Bug was spawned for the robot lane.

The wake itself is real: Lumi stood on the E point, the prompt read
"E   Wake the Tower Crane  (600 cubes  ·  30 parts)", one `try_use` woke the base and the level
went 1 -> 2. The wallet after the wake was 20000 cubes, 0 parts: charged once (600 / 30), then the
"+20K Cubes" reward (toast "Tower Crane is awake. Crane Court keeps cleaning when you fly on.").

## Result

| Station | Reach | Prompt / use | Camera |
|---|---|---|---|
| bin | solid; open ground 1.5 m off (as at every yard) | none (by design) | clear |
| Workbench (built) | open, leads out | `near_bench()` true at 1.7 m | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay (built) | open, leads out | "E   open the Bot Bay" | clear |
| wake console | open, leads out | wakes on E; none once woken (by design) | **billboard leg (known)** |
| rocket pad | open, leads out | "Rocket: choose where to fly" | clear |

- `--faryard-reach`: PASS before and after the three machines are built.
- **During the wake.** At +0.3 s both the landmark's `Body` and `AsleepBody` meshes are present; by
  +2 s only `Body` is. Lumi was not moved (0.0 m), the station prompts stay, and the same camera
  result holds at +0.3, +2 and +5 s.
- **Console camera (known fault).** The head-to-eye line meets the billboard leg's 0.8 x 6 x 0.8 m
  PROP collider 0.97 m from Lumi's head, and the leg's `Base/Deco` mesh is at 0.76 of the way from
  the eye to his chest, at Dressing-local (-4.45, -48.37), 1.11 m from the E point. Same numbers as
  CHECK-verdance-crane_court-sleeping; waking does not move or hide the billboard.
- **Framing.** From the console the crane's foot is at 0.34 of the frame height, its middle 2.7
  frame heights above, and its top behind the camera. From 12 m off the pad the base character's
  meshes stand between the eye and the crane's lower 3 m.
- **Robot lane.** The Scoopie made 4 bales (60.2 junk) and the Haul Bug hauled all 4, +24.09 cubes
  in 121 game s, 0 s stalled, 0 unstucks. The hex cleaned in that time ("Hex clean" toast).
