# CHECK-verdance-tank_hill-reloaded

Issue #98, Claude QA. Base `c11b84d9`. Verdance, Tank Hill (site 3), reloaded. The base was
restored to level 5, traced, and saved with `--save-dir`. A second process, without `--fresh`, then
loaded it with Continue, and the base was traced again. Headless. No game files changed.

**Result: save and Continue pass.** The census at the save and after the load are identical. The
two faults that show are both already on #98, and the load changes neither:

- the bus shelter roof the camera rests on behind the console (CHECK-verdance-tank_hill-live);
- the level-4+ Thrive planter on the Bot Bay's E point (CHECK-verdance-crane_court-restored).

No new regression; the existing ones are `tests/test_claude_check_tank_hill_live.gd` and
`tests/test_claude_check_crane_court_restored.gd`.

## Commands

```
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
  --orbit-hop=3 --hop-skip --check-state=save --save-dir=cc_th --time-scale=4
godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --orbit --no-intro \
  --save-dir=cc_th --check-state=load --check-hub=3 --time-scale=4
```

No seed flag (default world). Logs are in `CHECK-verdance-tank_hill-reloaded_logs/`. The probe is
the one from `ext/claude-check-verdance-crane_court-restored`. `--faryard-reach` was not run again
here: it gave PASS for this base in CHECK-verdance-tank_hill-sleeping, and it does not load saves.

SIMULATED: the chain was filled, the robot step was met by a spawned Scoopie, the base was woken
through `HubPurpose.wake` (+300 parts), the level was set to 5, and a Haul Bug was spawned. All of
this happened before the save.

## Result

| | At the save | After Continue |
|---|---|---|
| woken / level | true / 5 | true / 5 |
| built | Workbench, Bot Bay | Workbench, Bot Bay (Locker not built, its spot open) |
| robots | Bolt-0 Scoopie (work), Rivet-1 Haul Bug (idle) | the same two, same modes |
| cubes / parts | 910.73 / 331.00 | 910.73 / 331.00 |

The stations after the load gave the same results as before the save:

| Station | Reach | Prompt / use | Camera |
|---|---|---|---|
| bin | solid (its own BinBody); open ground 1.5 m off | none (by design) | clear |
| Workbench | open, leads out | `near_bench()` true at 1.7 m | clear |
| Locker spot | open, leads out | "Build here: Locker (600 cubes · 120 parts)" | clear |
| Bot Bay | solid: Thrive planter cyl at (5.2, 7.8) (known); open ground 1.5 m off | "E   open the Bot Bay" | clear |
| console | "building": in the base character's keep-off square (note); open ground 1.5 m off | none once woken (by design) | bus shelter roof (known) |
| pad | open, leads out | "Rocket: choose where to fly" | clear |

**Robot lane after the load.** The robots carried on from the save: 9 bales made and 9 hauled in
total, with +24.08 cubes in the 120 game s after the load, 0 s stalled and 0 unstucks. Before the
save they made +23.98 in 121 game s.

The load run's toasts were "Press M to see how much of the planet is clean" and "Pocket Change"
(cubes passed 1,000 after the load). There was no repeated wake toast or reward.
