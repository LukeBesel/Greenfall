# CHECK-verdance-stack_works-live

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Stack Works (site 4), live. The chain before the
wake is filled, then the base is woken with a real E at the console (`Interactables.try_use`, the
same path as the E key). It is traced 0.3 s, 2 s and 5 s after the press, and again once the wake
is over. Headless. No game files changed.

**Result: pass** (probe RESULT PASS). The console's E point is "building" because of the car
wreck already reported in CHECK-verdance-stack_works-reloaded. Lumi still wakes the base from open
ground 1.5 m off the E point.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=4 --hop-skip --check-state=live --time-scale=4
```

No seed flag (default world). Logs are in `CHECK-verdance-stack_works-live_logs/`. The probe is the
one from `ext/claude-check-verdance-crane_court-restored`. `--faryard-reach` for this base gave
PASS in CHECK-verdance-stack_works-sleeping, on the same snapshot.

What was SIMULATED or forced:

- the chain was filled with `HubWalk._fill_chain`;
- a Scoopie was spawned for the robot step;
- the wake price was granted;
- a Haul Bug was spawned.

The wake itself was played for real:

- Lumi stood on the nearest open ground to the E point, 1.5 m off it.
- The prompt read "E   Wake the Tall Stack  (600 cubes  ·  30 parts)".
- One `try_use` woke the base, and the level went from 1 to 2.
- The price was charged once. The wallet after the wake held 0 cubes and 400 parts: the granted
  600 cubes and 30 parts were spent, then the wake reward added the parts. The toast read "Tall
  Stack is awake ... Rocket fuel, still sealed ...".

## Result

| Station | Reach | Prompt / use | Camera |
|---|---|---|---|
| bin | solid (its own BinBody); open ground 1.5 m off | none (by design) | clear |
| Workbench (built) | open, leads out | `near_bench()` true at 1.7 m | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay (built) | open, leads out (level 2: no Thrive planter yet) | "E   open the Bot Bay" | clear |
| wake console | "building": the car wreck (known); open ground 1.5 m off | wakes on E; none once woken (by design) | clear |
| rocket pad | open, leads out | "Rocket: choose where to fly" | clear |

- **During the wake.** At +0.3 s, +2 s and +5 s:
  - Lumi was not moved;
  - the camera arm stayed at 6.2 m;
  - nothing stood between the eye and Lumi.
- **Framing.** From the console, the stack's foot is at 0.42 of the frame height. Its top is 5.4
  frame heights above the frame.
- **Robot lane.** The Scoopie made 4 bales from 60.0 junk, and the Haul Bug hauled all 4. They
  earned +24.25 cubes in 121 game s, with 0 s stalled, and a hex was cleaned ("Hex clean" toast).
