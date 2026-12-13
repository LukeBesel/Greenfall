# CHECK-verdance-crane_court-reloaded

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Crane Court (site 1), reloaded. The base was
restored to level 5, traced, and saved with `--save-dir`. A second process (no `--fresh`) then
loaded it with Continue, and the base was traced again. Headless. No game files changed.

**Result: save and Continue pass.** At the first look after the load, the wallet matched the save
exactly. The faults that show are known ones and are the same before and after the load:

- the billboard leg at the console (CHECK-verdance-crane_court-sleeping);
- the level-4+ Thrive planter on the Bot Bay's E point (CHECK-verdance-crane_court-restored).

No new regression.

## Commands

```
# run 1
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=1 --hop-skip --check-state=save --save-dir=cc_cc --time-scale=4
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --orbit --no-intro \
  --save-dir=cc_cc --check-state=load --check-hub=1 --time-scale=4
# run 2, with every cubes change logged with its caller (--check-cash-log; on by itself for load)
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=1 --hop-skip --check-state=save --save-dir=cc_cc2 --time-scale=4 --check-cash-log
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --orbit --no-intro \
  --save-dir=cc_cc2 --check-state=load --check-hub=1 --time-scale=4
```

No seed flag (default world). Logs are in `CHECK-verdance-crane_court-reloaded_logs/`. The probe is
the one from `ext/claude-check-verdance-crane_court-restored`, plus a cubes-change log added here.
That log hooks `EventBus.currency_changed` and prints the change with `get_stack()`.

SIMULATED before the save:

- the chain was filled, and its robot step was met by a spawned Scoopie;
- the base was woken with `HubPurpose.wake` (+20K cubes);
- the level was set to 5;
- a Haul Bug was spawned.

## Result

| | At the save | After Continue |
|---|---|---|
| woken / level | true / 5 | true / 5 |
| built | Workbench, Bot Bay | Workbench, Bot Bay (Locker spot open) |
| robots | Bolt-0 Scoopie, Rivet-1 Haul Bug | the same two |
| cubes / parts | 20910.84 / 31.00 | 20910.84 at the first frame after the load; 31.00 |

In both runs the "census now" line after the load showed 20920.84, which is 10 cubes more. Run 2's
log shows where they came from: one `research.gd:638 award_data` tick 28 s into the load run. That
is the research's own +10 income, which pays every ~28 game s in both runs, so it is not a load
fault. The wake reward was not paid a second time.

The stations after the load matched those before the save:

| Station | Reach | Prompt / use | Camera |
|---|---|---|---|
| bin | solid (its own BinBody); open ground 1.5 m off | none (by design) | clear |
| Workbench | open, leads out | `near_bench()` true at 1.7 m | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay | solid: Thrive planter (known); open ground 1.5 m off | "E   open the Bot Bay" | planter flowers in view (known) |
| console | open, leads out | none once woken (by design) | billboard leg (known) |
| pad | open, leads out | "Rocket: choose where to fly" | clear |

**Robot lane after the load.** Totals since the save run began, 120 game s after the load:

| Run | Bales made | Bales hauled | Cubes from bales | Haul Bug |
|---|---|---|---|---|
| 1 | 9 | 8 | +17.89 | in `to_bale` mode, 84.3 m from the pad, 77 m from where it stood |
| 2 | 9 | 9 | 5 bale sales of 5.9-6.1 each | idle 6.8 m from the pad |

The Scoopie worked about 28 m from the pad in both runs, and neither run stalled.

Run 1's long Haul Bug trip did not happen in run 2, and this probe does not log which bale it went
for. It is noted here as seen once and not reproduced, not as a fault.
