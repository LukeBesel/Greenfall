# CHECK-verdance-stack_works-restored

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Stack Works (site 4), restored: the base woken and
set to level 5. Headless. No game files changed.

**Result: pass** (probe RESULT PASS). Two faults already on #98 are present and unchanged at
level 5; no new fault, so no new regression:

- the car wreck at the console (CHECK-verdance-stack_works-reloaded);
- the level-4+ Thrive planter on the Bot Bay's E point (CHECK-verdance-crane_court-restored).

The probe does not fail on either, because open ground lies within 2.5 m and the prompt shows
there.

## Command

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=4 --hop-skip --check-state=restored --time-scale=4
```

- No seed flag (default world).
- Logs are in `CHECK-verdance-stack_works-restored_logs/`.
- The probe is the one from `ext/claude-check-verdance-crane_court-reloaded`.
- `--faryard-reach` for this base gave PASS in CHECK-verdance-stack_works-sleeping.

SIMULATED: the chain was filled and a Scoopie spawned for its robot step. The base was woken with
`HubPurpose.wake` ("Rocket fuel" toast, +400 parts), set to level 5, and a Haul Bug was spawned.

## Result

| Station | Reach | Prompt / use | Camera |
|---|---|---|---|
| bin | solid (its own BinBody); open ground 1.5 m off | none (by design) | clear |
| Workbench (built) | open, leads out | `near_bench()` true at 1.7 m | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay (built) | solid: Thrive planter cyl at (5.2, 7.8) (known); open ground 1.5 m off | "E   open the Bot Bay" | clear |
| wake console | "building": car wreck `prop_rects` 1.78 × 4.3 m at (-15.64, -45.77) (known); open ground 1.5 m off | none once woken (by design) | clear |
| rocket pad | open, leads out | "Rocket: choose where to fly" | clear |

**Robot lane.** The Scoopie made 4 bales from 60.0 junk and the Haul Bug hauled all 4, for +24.25
cubes in 121 game s. Nothing stalled, and a hex was cleaned.
