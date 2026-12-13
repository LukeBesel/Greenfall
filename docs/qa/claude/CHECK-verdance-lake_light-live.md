# CHECK-verdance-lake_light-live

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Lake Light (site 6), live: the chain before the
wake is filled. The base is then woken by a real E at the console (`Interactables.try_use`, the
path the E key takes). It is traced 0.3, 2 and 5 s after the press, and again once the wake is
over. Headless. No game files changed.

**Result: pass** (probe RESULT PASS). No fault was found, so there is no regression.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=6 --hop-skip --check-state=live --time-scale=4
godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=6 --hop-skip --faryard-reach --faryard-reach-quit
```

No seed flag (default world). Logs are in `CHECK-verdance-lake_light-live_logs/`. The probe is the
one from `ext/claude-check-verdance-lake_light-restored`, unchanged.

Simulated (marked SIMULATED in the log):

- the chain was filled with `HubWalk._fill_chain`, which builds the Workbench and the Bot Bay;
- the chain's robot step was met by a spawned Scoopie;
- the wake price was granted;
- a Haul Bug was spawned for the robot lane.

The wake itself is real:

- the prompt read "E   Wake the Lighthouse  (600 cubes  ·  30 parts)";
- one `try_use` woke the base, and the level went from 1 to 2;
- the price was taken once: the wallet after the wake held 30000 cubes and 0 parts, which is
  the "+30K Cubes" reward and nothing else;
- the toast read "Lighthouse is awake. Lake Light keeps cleaning when you fly on."

## Result

| Station | Reach | Prompt / use | Camera |
|---|---|---|---|
| bin | solid; open ground 1.5 m off (the same at every yard) | none (by design) | clear |
| Workbench (built) | open, leads out | `near_bench()` true at 1.7 m | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay (built) | open, leads out | "E   open the Bot Bay" | clear |
| wake console | open, leads out | wakes on E; no prompt once woken (by design) | clear |
| rocket pad | open, leads out | "Rocket: choose where to fly" | clear |

- `--faryard-reach` passes before and after the three machines are built.
- **During the wake:**
  - Lumi was not moved, and the camera arm stayed at 6.2 m.
  - The lighthouse's `AsleepBody` mesh was there at +0.3 s and gone by +2 s.
  - Nothing came between the eye and Lumi at +0.3, +2 or +5 s.
- **Framing:** these are the same as in CHECK-verdance-lake_light-restored, so waking changes
  nothing here.
  - From the console, the lamp room is 2.8 frame heights above the frame.
  - From 12 m off the pad, a town building hides the tower's lower 3 m, and the tower's middle
    falls under the hub card.
  - These are Q04's framing notes, not blockers.
- **Robot lane:** the Scoopie made 4 bales from 59.4 junk, and the Haul Bug hauled all 4. That
  earned +23.81 cubes in 121 game s, with 0 s stalled.
