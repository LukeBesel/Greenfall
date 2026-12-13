# CHECK-verdance-tank_hill-sleeping

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Tank Hill (site 3), sleeping: the base as the
rocket leaves Lumi there (no chain step filled, not woken, level 1, nothing built). Headless. No
game files changed.

**Result: pass, apart from one fault already on #98**: the bus shelter roof the play camera rests
on behind the Tank Hill console (CHECK-verdance-tank_hill-live). It is there asleep too. There is
no new fault, so no new regression; the existing one is
`tests/test_claude_check_tank_hill_live.gd` on branch `ext/claude-check-verdance-tank_hill-live`.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=3 --hop-skip --check-state=sleeping --time-scale=4
godot --headless --path . -- --fresh --orbit --no-intro --orbit-hop=3 --hop-skip --faryard-reach --faryard-reach-quit
```

No seed flag (default world). Logs in `CHECK-verdance-tank_hill-sleeping_logs/`. The probe is the
one from `ext/claude-check-verdance-lake_light-restored` (unchanged). Only the robot lane is
SIMULATED: one Scoopie and one Haul Bug spawned at the hub, as the Bot Bay does (none is built
asleep).

## Result

| Station | Reach | Prompt | Camera |
|---|---|---|---|
| bin | solid; open ground 1.5 m off (as at every yard) | none (by design) | clear |
| Workbench spot | open, leads out | "Build here: Workbench (150 cubes)" | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay spot | open, leads out | "Build here: Bot Bay (450 cubes · 20 parts)" | clear |
| wake console | "building"; open ground 1.5 m off | "Hill Tank: asleep. Clean hexes here to wake the Hill Tank: 0 / 4" | **bus shelter roof (known)** |
| rocket pad | open, leads out | "Rocket: choose where to fly" | clear |

- `--faryard-reach`: PASS before and after the three machines are built.
- **Console.** The E point is "building" to TargetReach: it is inside the base character's
  22.2 m keep-off square (grown 1 m), as found in the live check. Lumi is set 1.5 m off on open
  ground and gets the asleep prompt. This is a note, not a block. The eye rests at site-local
  (24.46, -31.11), 3.16 m up, and the line from it to Lumi's chest passes through the shelter roof
  (`Furniture/Furniture_0_-1`, `no_collide`) 0.24 of the way from the eye. The numbers are the
  same as in the live check, so the fault does not depend on the state.
- **Framing.** From the console the tank's foot is at 0.41 of the frame height, and its middle
  and top are above the frame. From 12 m off the pad the foot is at 0.29 and the middle at 0.05,
  in frame, with the top above.
- **Robot lane.** 45.5 junk went into 3 bales, and all 3 were hauled in 120 game s, for +5.15
  cubes. There were 0 s of stall and 0 unstucks. Each bale paid about a third of what it pays at
  a woken base (live: +23.99 for 4 bales). That is by design: every sale is scaled by
  `Hub.trade_mult()` = `sell_growth ^ far_restored() / pace` (automation/hub.gd:144), and no far
  base is restored here.
