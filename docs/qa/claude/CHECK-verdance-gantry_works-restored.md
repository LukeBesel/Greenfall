# CHECK-verdance-gantry_works-restored

Gantry Works (Verdance site 7, the Gantry Crane), restored. Its Workbench, Locker and Bot Bay are
built in a player's order, 0.8 s apart, then it is woken; level 5, with the rocket parked on the pad.
Snapshot `c11b84d9`, branch `ext/claude-check-verdance-gantry_works-restored`. Headless. No seed
(default world).

**Result: one fault, the parked rocket, first found in CHECK-verdance-garden_row-restored.** All
three yard machines are in the robots' map, and the Haul Bug steered round each in 2 of 2 runs. The
rocket's solid is not in the map, and the Haul Bug drove through the rocket's middle in 2 of 2 runs.
Lumi's side passes.

## Commands

```
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip \
  --chk-site=7 --chk-state=restored --chk-cross --chk-lane=240 --time-scale=4 --crew-debug
# repeat (lane 60 s):
godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip \
  --chk-site=7 --chk-state=restored --chk-cross --chk-lane=60 --time-scale=4
```

The probe is `tools/claude/check_probe.gd` + `check_steps.gd`, with one change: the restore order,
explained in "Probe correction" below. `machine-map` now also prints each machine's shapes, whether
they are visible and enabled, and what Lumi's TargetReach says at the machine's centre.

Logs:
- `CHECK-verdance-gantry_works-restored_logs/restored_run1.txt` and `restored_run2.txt`;
- `artifact_wake_first.txt`: the old order, kept as evidence for the correction.

**Simulated:**
- the restore: `FarYard.build(7, id, true)` for bench, Locker and Bot Bay 0.8 s apart, then `HubPurpose.wake(7, true)`, level 5, prefab state 5 / 1.0;
- the lane's robots;
- the wallet;
- the crossing teleports.

## Trace (pass)

| Station | pad-local (m) | own E offered | walk grid in E disc, joined to the rocket |
|---|---|---|---|
| Rocket ("choose where to fly") | 0.0, 0.0 | 8/8 | 18/18 |
| Locker ("open locker") | 6.9, 6.7 | 5/5 | 50/50 |
| Bot Bay ("open the Bot Bay") | 6.0, 14.1 | 6/6 | 56/56 |
| Workbench | -8.0, 14.0 | 8/8 | 86/86 |
| Bin (walk-in) | -8.0, 5.2 | - | 65/65 |
| Gantry Crane foot | 23.0, -33.8 | none after the wake (by design) | 66/68 |

- **Walk grid:** 16 006 of 16 039 free cells within 48 m are joined.
- **Machines:** the bench, Locker and Bot Bay are visible, enabled and solid for Lumi; TargetReach says "solid" at the bench and Locker centres.
- **Robots' map:** `faryard7` has 8 circles, and all three machines are in it.
- **Lane, 240 game s at 4x:**
  - 3 hexes, 8 bales (48.3 cubes), unloads 0.0 m from the depot.
  - Nothing inside a building, a machine or the ship, nothing parked on an E point, and no `[crew]` stall or no-path lines.
- **Forced crossings:** a loaded Haul Bug was put 5 m beyond each solid, on its way home through it. It steered round every mapped solid in 2 of 2 runs, with 0 frames inside: the bench, the Locker, the Bot Bay's three bodies, and the bin bay's lamp post.

## The fault: the parked rocket (see CHECK-verdance-garden_row-restored)

`HubHop/ParkedShip/ShipSolid` has none of its 9 circles in the map. The Haul Bug's track in run 2,
with the ship's axis at (0, -0.7):

```
(1.6,-4.3) (0.4,-2.4) (-0.4,-0.9) (-1.4,0.8) (-2.3,2.5)
```

The bug passes 0.4 m from the rocket's axis, straight through its middle. Run 1 gives the same line,
`(0.5,-2.6) (-0.4,-0.9) (-1.3,0.6)`, with 25 and 27 frames under the hull. The upward ray's first
hull surface was 0.71 m above the bug, which is the lower interior of the hull.

The cause and the repro are in `CHECK-verdance-garden_row-restored.md`. This run confirms the fault
at a second base.

## Probe correction (affects earlier restored / reloaded traces)

Earlier probes restored a far base by waking it first (`HubPurpose.wake(i, true)`) and then building
its yard. In that order:
- `FarYard.is_built(i, "bench")` is already true after the wake. This is the old-save rule in `planet/sites/far_yard.gd:91-99`: a woken base with no yard record had its bench.
- So `build(i, "bench")` returned false, and the bench model stayed as `_make` left it: hidden, with its collider disabled.
- `artifact_wake_first.txt` shows it: `bench model FieldBench visible false`, `disabled true`, TargetReach free at its centre.
- In that run a Haul Bug idled at the bench's centre for 20 game s, which looked like the #98 map fault but was this artifact.

**Affected:**
- my CHECK-verdance-garden_row-restored (corrected on its branch);
- the pre-save half of CHECK-verdance-gantry_works-reloaded and CHECK-verdance-garden_row-reloaded. Their after-Continue traces are fine: the load rebuilds the yard from the saved record.
  - This also explains the unexplained note in garden_row-reloaded: its Workbench E disc had 99 free cells before the save and 85 after. There was no bench solid before the save.

The same probe's other shortcut was building all three machines in one frame. That left the Locker
at 0.05 scale when `_block` ran, so it stayed out of the map. This is the known #98 timing fault, but
stronger than in a player's order. With the machines 0.8 s apart, all three are in the map.

**Is it a game fault?** Only through a free wake with no yard record, which is a dev and test path
(`wake(i, true)`). In play, the chain needs the bench built before the wake, so the record exists.
Not counted as a fault.

No regression test for this check. The parked-rocket repro is the probe's `--chk-cross` line (see the Garden Row note).
