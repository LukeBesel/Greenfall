# CHECK-verdance-stack_works-sleeping

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Stack Works (site 4), sleeping: the base as the
rocket leaves Lumi there (no chain step filled, not woken, level 1, nothing built). Headless. No
game files changed.

**Result: pass** (the probe's own verdict is PASS). The only thing of note is a fault already on
#98: the car wreck at the Stack Works console (CHECK-verdance-stack_works-reloaded). It is there
asleep too. That wreck makes the console's E point "building", but Lumi still gets the prompt
1.5 m off. Its regression is `tests/test_claude_check_stack_works_reloaded.gd` on branch
`ext/claude-check-verdance-stack_works-reloaded`.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=4 --hop-skip --check-state=sleeping --time-scale=4
godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=4 --hop-skip --faryard-reach --faryard-reach-quit
```

No seed flag (default world). Logs in `CHECK-verdance-stack_works-sleeping_logs/`. The probe is
the one from `ext/claude-check-verdance-lake_light-restored` (unchanged). Only the robot lane is
SIMULATED: one Scoopie and one Haul Bug spawned at the hub.

## Result

| Station | Reach | Prompt | Camera |
|---|---|---|---|
| bin | solid; open ground 1.5 m off (as at every yard) | none (by design) | clear |
| Workbench spot | open, leads out | "Build here: Workbench (150 cubes)" | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay spot | open, leads out | "Build here: Bot Bay (450 cubes · 20 parts)" | clear |
| wake console | "building" (car wreck, known); open ground 1.5 m off | "Tall Stack: asleep. Clean hexes here to wake the Tall Stack: 0 / 4" | clear |
| rocket pad | open, leads out | "Rocket: choose where to fly" | clear |

- `--faryard-reach`: PASS before and after the three machines are built.
- **Console.** The keep-off rect behind "building" is the wreck's `prop_rects` entry at site-local
  (-15.64, -45.77), 1.78 × 4.3 m, grown 1 m. That is the same rect as in the reloaded check, so
  the wreck stands there before any wake.
- **Framing.** From the console the stack's foot is at 0.42 of the frame height, its middle 0.9
  frame heights above the frame and its top 5.4 above. From 12 m off the pad the foot is at 0.29
  and the middle just above the frame (-0.08). These are framing notes only.
- **Robot lane.** 43.7 junk went into 3 bales, and all 3 were hauled in 120 game s, for +5.13
  cubes, with 0 s stall. The asleep rate is by design (`Hub.trade_mult()`; see
  CHECK-verdance-tank_hill-sleeping).
