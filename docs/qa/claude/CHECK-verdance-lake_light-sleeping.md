# CHECK-verdance-lake_light-sleeping

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Lake Light (site 6), sleeping: the base as the
rocket leaves Lumi there (no chain step filled, not woken, level 1, nothing built). Headless. No
game files changed.

**Result: pass** (probe RESULT PASS). No fault, so there is no regression.

## Command

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=6 --hop-skip --check-state=sleeping --time-scale=4
```

No seed flag (default world). Logs in `CHECK-verdance-lake_light-sleeping_logs/`. The probe is the
one from `ext/claude-check-verdance-crane_court-restored`. `--faryard-reach` for this base gave
PASS in CHECK-verdance-lake_light-live and -restored on the same snapshot. Only the robot lane is
SIMULATED: one Scoopie and one Haul Bug spawned at the hub.

## Result

| Station | Reach | Prompt | Camera |
|---|---|---|---|
| bin | solid (its own BinBody); open ground 1.5 m off | none (by design) | clear |
| Workbench spot | open, leads out | "Build here: Workbench (150 cubes)" | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay spot | open, leads out | "Build here: Bot Bay (450 cubes · 20 parts)" | clear |
| wake console | open, leads out (E point itself clear) | "Lighthouse: asleep. Clean hexes here to wake the Lighthouse: 0 / 4" | clear |
| rocket pad | open, leads out | "Rocket: choose where to fly" | clear |

- **Framing (Q04's notes, not blockers).** These match the live and restored checks:
  - from the console, the lamp room is 2.8 frame heights above the frame;
  - from 12 m off the pad, the tower's middle is under the hub card.
- **Robot lane.** The Scoopie made 3 bales from 42.8 junk. The Haul Bug hauled 2 and was on its way
  to the depot with the third when the 121 game s ended. They earned +3.44 cubes, with 0 s
  stalled. The low earnings are the asleep rate (`Hub.trade_mult()`), which is by design.
