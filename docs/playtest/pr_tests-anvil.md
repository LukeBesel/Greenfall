Requested by Lucas

NOT READY: one test failed in the first run and its cause is not known yet. The next run is asked for, no result yet. It also needs a review.

## What is new

Tests for the models of Anvil that no test named so far. Each piece is built by itself, without a planet. The tests look at four things: it stands on the ground (or goes as deep into it as its footing is meant to), all its numbers are finite and no error comes up, it stays under a limit of triangles, and after it is freed no node and no mesh of it is left.

Nothing changes for the player.

## What was changed

Only new files:

- `tests/test_anvil_rail_yard_props.gd`: everything beside the rails of Engine Nine (`rail_yard_props.gd`): switch stand, buffer stop, signal, shed, fuse box, brake wheel, waybill board, platform, loader, water crane, turntable, fallen pipe, book, the five signs and the five gardens. Also platforms of three lengths, the loader's rope, and the workshop's own parts.
- `tests/test_anvil_cast_kit.gd`: the hot side of the casting yard (`cast_fire_props.gd`) and its workshop (`cast_kit.gd`): furnace, ladle, track, the moulds, vent and stream. Metal runs only at the gate that is poured, heat belongs to one furnace alone, bars, rivets, heaps and raised letters come out as asked.
- `tests/test_anvil_small_pieces.gd`: walls, arches, stacks, stones and ivy of the foundry land (`anvil_land_kit.gd`), chairs, table, clocks, turf, valves, moorings and grass rolls of the first jobs (`foundry_job_props_row.gd`, `foundry_job_props_water.gd`), the turbine's rotor (`anvil_rotor.gd`) and the bucket-wheel reclaimer (`reclaimer.gd`). The shapes of the land are also checked for missing faces.

Each has its `.uid` file.

Left out on purpose: `light_scene.gd` (a film) and the developers' tools `anvil_tour.gd`, `anvil_preheat_record.gd`, `anvil_outskirts_shots.gd`, `outskirts_preview.gd` and `finish_preview.gd`. The crane, ring and train models already had tests.

## How it was tested

First run, on 6f32fbec2 (merged with three other branches):

- `test_anvil_rail_yard_props`: 6 of 6 passed, 1 s
- `test_anvil_cast_kit`: 9 of 9 passed, 1 s
- `test_anvil_small_pieces`: 15 of 16 passed, 2 s. `test_what_lies_flat_goes_on_below_the_ground` failed: after a patch of laid turf at Slagback Quarry is freed, one of its two meshes is still there.

**The cause of that failure is not known yet.** Read so far: the game's code for the turf (`foundry_job_props_water.gd`, `_blades`), the art kit and the engine's own files for such grass keep nothing that would hold it. The failure did not say which of the two meshes stayed. The first guess was that the test held the grass itself, because it counted the blades; but the engine lets go of such things after every line, so reading alone does not prove that.

Changed since, not run yet:

- The failure now names what is left and how often it is held.
- The blades are counted in a function of their own.
- New: `test_laid_grass_is_gone_once_freed` frees an empty grass node, the game's laid grass, and laid grass that was counted, one after the other. If the first fails it is the engine, if only the later ones fail it is the game or the counting. It also writes down what is left when the blades are counted the old way.

No code of the game was changed.

## Seen on the way, not changed here

- The reclaimer draws about 57,700 triangles near, 22,700 on Low and 9,300 far away. `docs/ART_PIPELINE.md` asks for 3,000 to 9,000 near and under 700 far. The two big machines on Ochre are as heavy. The test only holds the reclaimer to what it is now.

## UNTESTED

- UNTESTED: `test_anvil_small_pieces.gd` as it is now, and all three files a second time in a row.
- UNTESTED: how the pieces look. The tests read numbers, they draw nothing.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
