# Handoff: Wave two F116 to F120 (scanner and active exploration)

Branch `fable/verdance-F116-2e4c937`, base `codex/planet-one` 2e4c937b. New files only. No PR, nothing merged, nothing wired.

| ID | State | Result |
|---|---|---|
| F116 | Done | On the real ground no strong reading points at a part Lumi cannot walk to. Prototype walking-distance reading in `systems/fable/f116/reach_clue.gd`. |
| F117 | Done | A reading-only walker always digs in normal play (11% over the straight line). 8 of 39 stuck at the water at Coil 4 on a dug-out bank. Stateless escape cue in `systems/fable/f117/climber.gd`. |
| F118 | Done | The game's target flips every frame on any midline; hysteresis with immediate release in `systems/fable/f118/sticky_target.gd`. |
| F119 | Released, not started | The coordinator gave it to another worker. |
| F120 | Released, not started | The coordinator gave it to another worker. |

Each `docs/fable/F11x.md` has the numbers, the commands and the wiring Codex would need.

## Open for Codex or Lucas

1. F117 and F118 both replace the line `target = field.nearest_part(...)` in `player/detector.gd`. If both are wanted, the hold (F118) should wrap the choice the cue makes (F117).
2. Whether hover or shallow water counts as walkable for F116 and F117. The prototypes close every water block.
3. `systems/events.gd` `_start_signal` and `_update_signal` measure the rare signal's distance on the flat x/z plane on a globe (details in F118.md). For the F119 owner.

## Reuse

- `systems/fable/f116/ground.gd` builds the real Verdance ground the way the game does. Never use a plain `BellfordRiver.carve` on `p.hubs`.
- `tools/fable/f116/compare.gd` gives the shore sample and rolled parts; `tools/fable/f118/scan.gd` drives the real `PartDetector` node frame by frame.
- A new script needs `godot --headless --path . --import` before a tool scene sees it. Wrap tool scenes in `timeout`.

Tests: `tests/test_fable_116.gd` 6 of 6, `tests/test_fable_117.gd` 4 of 4, `tests/test_fable_118.gd` 6 of 6. The full suite was not run for this branch.
