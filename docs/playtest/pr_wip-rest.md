Requested by Lucas: look through the eight `team/wip-*` branches saved on 23 December, and finish the most useful part that is still missing.

## What is left of the eight branches

Nothing is missing. All eight tips are already merged into `team/update-one`, and I compared every line they added with the files as they are now.

| Branch | Still in the game? |
| --- | --- |
| wip-hitches | Yes. `base_keepers.gd` now places the robots of all bases at once (better). The hint lines in `command_overlay.gd` now follow the player's own keys and text size (better). The trial copy `h7_old_procmesh.gd` is gone |
| wip-robot-ways | Yes. Three lines of `test_crew_way_out.gd` changed later |
| wip-trash-piles | Yes |
| wip-base-round-three | Yes. Three salt colours in `ochre/sites.gd` have other values now |
| wip-ground | Yes. The haul road shader, `ending_stats.gd`, `crew_pace.json` and the homeward files have later versions. Never started on that branch: burnt-out whites and the "not seen" list. Never measured: what its ground costs on Low |
| wip-fireflies | Yes |
| wip-late-verdance-two | Yes. The Depot line in `objectives.gd` was rewritten later (better) |
| wip-first-arrival | Yes |

`wip-first-arrival-two` was left out on purpose, as the job said.

## What was wrong

wip-hitches was about single long frames when something is built for the first time. One was left: **the rocket**. `docs/MERGE_QUEUE.md` has the measurement: on the 2019 MacBook the first rocket stopped the game once for 11.7 s.

Nothing of the rocket is in the world until the player builds it. Its shaders were in no part of `data/shader_preheat.json`, and `RobotsAhead` drew robots and machines ahead but not the rocket. So its model file, its shaders and their pipelines all came in the one frame that puts it on the pad.

## What changed

- `robots/robots_ahead.gd`: while there is no rocket yet, it is drawn once ahead in the hidden view, like the other machines.
- `automation/ship_model.gd`: `fetch()` reads the rocket's model file on a thread before that, the way `AssetLib.lite_ahead` does. A rocket that is built meanwhile takes the file over.
- `data/shader_preheat.json`: what the rocket and its first flight need, in the parts that are made in play. The loading screen has nothing more to wait for.
- `tools/scene_freezes/find_audit.gd`: the check of finds and cosmetics builds the rocket too (new, crashed, patched, mended, Mk I to VII, the dust and smoke of the first flight), so `tests/test_finds_ready.gd` fails when a later rocket part is not prepared. The test now also says which vertex formats are missing.
- `systems/camp/yard_builds.gd`: asking whether a build for the whole game stands writes nothing into the save any more (two lines).
- `docs/qa/scene_freezes.md`: a short note.

## Tests

**Not ready: one repair waits for its test.** Run on 25 December on `dc4e775e2`, merged with `team/update-one` 6f32fbec2 and three other helpers' branches. No graphics chip:

| Test | Result |
| --- | --- |
| `test_finds_ready` | 5 tests. 4 passed. One is marked failed only for the texture warnings this laptop is known for |
| `test_rocket_ready` | 5 tests. 4 passed, **1 failed**: `test_drawing_ahead_leaves_nothing_in_the_save` found an empty `yard_global` record. Repaired since |
| `test_robots_ahead` | 8 of 8 passed, also the rocket that is built while its file is read |
| `test_shader_preheat` | 14 of 14 passed |
| `test_ship` | 11 of 11 passed |
| `test_shuttle` | 9 of 9 passed |
| `test_ship_solid` | 2 of 2 passed |

Asked for on the newest commit (merged with `team/update-one` f58f42088), no result yet: `test_rocket_ready`, and beside it `test_finds_ready`, `test_shader_preheat` and `test_hub_plan`, because the list was merged again and `yard_builds.gd` changed. `test_rocket_ready` on the version without this change is still in the queue too.

## Review

Reviewed by a second helper, twice, by reading only. The first review found four things, all changed since:

- The game could have stood still for good when the rocket was built just while its file was being read. `ShipModel._load()` now takes the file over from the thread, and `test_robots_ahead` has a test for it.
- Drawing the rocket ahead left an empty `ship_style` record in the save. It is taken out again.
- The audit's "patched" rocket had no straps. It has them now.
- The test of the file read ahead compared meshes with themselves.

The second review read these repairs and saw no fault in them:

- The one new waiting loop (`ShipModel.fetch`) ends when the thread is done, when the ship is built meanwhile, and when the reading is called off. Quitting waits for the thread and serves the renderer (`FileLine.drop`). Flying, the map and the Locker take the file over the same way.
- The file is not read twice. The meshes stay in memory from then on (the file is 1.8 MB), as they did before from the first rocket on.
- The record in the save is made and taken out in one go, so no save can fall between.

The test run then found what both reviews had missed: the question whether the rocket is built (`YardBuilds.built`) made an empty `yard_global` record in the save. Now it only reads, as it already did for the builds of one base.

It is still needed after the newest work on films and shaders in `team/update-one`: nothing there prepares the rocket, and `docs/MERGE_QUEUE.md` still lists its stop as open. The branch no longer merged by itself: `data/shader_preheat.json` had new entries on both sides. It is merged now, and every entry of both sides is in the list once (compared by a script).

## UNTESTED

- The `yard_builds.gd` repair and the newest merge (see Tests).
- The time saved. The tests run without a graphics chip, so the 11.7 s has not been measured again on a Mac or on Windows. That these shaders are the cause is what the code shows, not a measurement.
- The drawn game: I did not look at the rocket on screen. Its look is not changed.
- Some work is still done in the frame that builds the rocket: its nodes, and the shape Lumi bumps into (`HubHop.solid_shape`, which reads the ship's larger meshes back from the graphics chip).
- The parts of the crashed and the patched rocket are still cut to the hull in one frame, during the first flight and at the crane.
- The rocket is drawn ahead a while after the game has started, behind everything else that is made in play. Somebody who continues a game and builds the rocket at once may still get part of the old stop.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
