# CHECK-verdance-lake_light-reloaded

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Lake Light (site 6), reloaded. The base was
restored to level 5, traced, and saved with `--save-dir`. A second process, without `--fresh`,
then loaded it with Continue and traced it again. Headless. No game files changed.

**Result: pass.** Both runs gave probe RESULT PASS. The census at the save and after the load are
identical. The only fault seen is one already on #98: the level-4+ Thrive planter on the Bot Bay's
E point (CHECK-verdance-crane_court-restored). It is the same before and after the load.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=6 --hop-skip --check-state=save --save-dir=cc_ll --time-scale=4
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --orbit --no-intro \
  --save-dir=cc_ll --check-state=load --check-hub=6 --time-scale=4
```

No seed flag (default world). Logs are in `CHECK-verdance-lake_light-reloaded_logs/`. The probe is
the one from `ext/claude-check-verdance-crane_court-reloaded`; in the load state it also logs every
change to cubes, with its caller.

SIMULATED before the save:

- the chain was filled and a Scoopie spawned;
- the base was woken with `HubPurpose.wake` (+30K cubes);
- the level was set to 5;
- a Haul Bug was spawned.

## Result

| | At the save | After Continue |
|---|---|---|
| woken / level | true / 5 | true / 5 |
| built | Workbench, Bot Bay | Workbench, Bot Bay (Locker spot open) |
| robots | Bolt-0 Scoopie, Rivet-1 Haul Bug | the same two |
| cubes / parts | 30910.66 / 31.00 | 30910.66 / 31.00 (first frame and census) |

Every cubes change after the load had a normal source:

- research income: +10 every ~28 game s;
- bale sales: about +6 each;
- one hex clean: +121.75 for the hex, +100 research, +25 hex level.

The wake reward was not paid again.

Each station traced the same after the load as before the save:

| Station | Reach | Prompt / use | Camera |
|---|---|---|---|
| bin | solid (its own BinBody); open ground 1.5 m off | none (by design) | clear |
| Workbench | open, leads out | `near_bench()` true at 1.7 m | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay | solid: Thrive planter at (5.2, 7.8) (known); open ground 1.5 m off | "E   open the Bot Bay" | clear |
| console | open, leads out | none once woken (by design) | clear |
| pad | open, leads out | "Rocket: choose where to fly" | clear |

**Robot lane after the load.** The robots carried on from the save. In total they made 9 bales and
hauled all 9. The crew earned +29.99 cubes in the 121 game s after the load, with 0 s stalled, and
cleaned a hex.
