# Pull request text: team/playtest-frame-costs

Title: **Less work for the processor in every frame: robots, Lumi, the ground and the scales**

Requested by Lucas (jobs 4 and 25 of docs/PLAYTEST_TASKS.md, W4 of the newer list)

**DRAFT. The five repairs are written and committed. Their tests wait in the queue and have NOT run yet, and nobody has reviewed them yet.**

## What was wrong

On an ordinary Windows laptop the game runs at about 25 frames a second on Low, and the processor is the limit. This is the list of what the scripts do in every frame, found by reading and put in order with one headless measurement (`tools/script_cost.gd`), taken before the repairs.

How to read the numbers: milliseconds a picture, 240 pictures each, without drawing, debug build, on a laptop that was busy with other programs. They are much too high in absolute terms. Only the order counts. "Yard" = standing in a new game, "walk" = walking there, "robots" = 100 robots at the start base. One physics tick runs 60 to 120 times a second, so two to five times in a frame at 25 frames a second. Line numbers are those of the version before this branch.

| | Where | ms a picture | Why, and how often in a frame |
|---|---|---|---|
| 1 | `robots/sphere/sphere_crew.gd:2606` `_tick` | robots 45.2 | Up to 48 near robots, each in every frame: a name string is built and the ground streamer gets a new centre (`:2853`), the badge is looked up by its path, the state for the talk line is worked out |
| 2 | `planet/sphere/sphere_bot.gd:133` `step` | robots 43.0 | 48 robots, each: two searches for neighbours (54 dictionary lookups) and 4 ground heights: about 2,600 lookups and 190 heights. **Repaired (1, 2)** |
| 3 | `player/patch.gd:512` `_tick` | 2.2 to 3.7 **a tick** | 7 ground heights in the motor, one more as a safety check, the hex under Lumi for the water can even when it is full, up to 6 water checks at a shore, two node lookups by path. **Partly repaired (3)** |
| 4 | `planet/orbit/sphere_junk_view.gd:115` | walk 7.6, robots 14.6 | Pieces of trash near Lumi: `_pump` in every frame, `update_bands` every 0.2 s; longest single call 349 ms |
| 5 | `planet/sphere/sphere_streamer.gd:376` `_update_wants` | yard 1.0, robots 12.5 | Every 0.15 s: for every wanted chunk the ground height under every robot again, and for every robot a walk over every chunk of the planet. **Repaired (5)** |
| 6 | `planet/orbit/orbit_planet.gd:666` | walk 9.7 | While Lumi moves: the trash of new hexes is laid (`_drain_fill`) and the view of it rebuilt (`junk_view.rebuild`) |
| 7 | `fauna/fauna.gd:1438` | yard 3.2, walk 9.2 | The animals round Lumi (far ones already only every 3rd or 6th frame), then all of them are drawn; longest single call 460 ms, cause not looked for |
| 8 | `systems/achievements.gd:254` | about 3 on average | In truth one call a second of 90 to 150 ms: the Codex scan, two passes over all achievements and the designs in the same frame. That would be a regular stutter |
| 9 | `plants/town_green.gd:820` | yard 3.4, walk 5.4 | Growing works to a time budget, so it takes what it is given |
| 10 | `planet/sites/hinterland.gd:687` | yard 1.8, walk 5.2 | Decides the land ahead, up to 4 ms a frame, then rebuilds it in one call; longest 137 ms |
| 11 | `robots/sphere/bot_life.gd:64`, `robots/sphere/bot_badge.gd:259` | robots 5.3 and 3.1 | 48 each: the talk state a second time, a new array and colour for each badge |
| 12 | `story/objectives.gd:1940`, `story/waypoint.gd:271` | 1.7 to 3.0 and 1.6 to 3.5 | New arrays of panels in every frame, and `any_modal_open()` (`scenes/slice_orbit.gd:696`): node lookups and a group list, asked eight to ten times a frame by different scripts |
| 13 | `ui/hud.gd:680`, `ui/event_hud.gd:306` | 1.9 to 2.2 and 0.8 to 1.5 | `tr()` and string building in every frame, also when the text stays the same |
| 14 | `planet/sky_director.gd:119` | 0.6 to 1.1 | About 26 shader values and 35 light and sky settings in every frame, several of them constant. The script is cheap; what the engine does after a changed sky is not in this number |
| 15 | `automation/depot.gd:215` | not in the measured list | Every bale of the world against every scale in every tick (60 to 120 a second). Grows with the bales lying about. **Repaired (4)** |

Next in line: `planet/sphere/sphere_cam.gd` (2.5, and 0.2 to 0.4 a tick), `player/patch_model.gd:938` (1.4 to 1.8), `player/pickup_fx.gd:191` (0.9).

## What changed

The repairs are meant to change nothing a player sees; the tests compare the old rule with the new one.

1. **Robots look up who is near them once a step** (`planet/sphere/sphere_swarm.gd`, `sphere_bot.gd`): one search instead of two, and only in the buckets that can hold a neighbour.
2. **A standing robot does not ask for the ground again, a driving one asks three times instead of four** (`planet/sphere/sphere_surface.gd`, `sphere_bot.gd`).
3. **Lumi's step asks for the ground two to five times instead of seven, and a full water can does not look up where he is** (`planet/sphere/sphere_motor.gd`, one line in `player/patch.gd`).
4. **A scale watches the bales near it** (`automation/depot.gd`): the bales within 8 m, looked up five times a second and at once when the number of bales changes. One line in `tests/fixtures/f041/bale_race.gd`, because that fixture puts a bale on the plate by hand.
5. **The ground streamer asks for the height under each robot once per look** (`planet/sphere/sphere_streamer.gd`), and measures only the chunks near that robot instead of every chunk of the planet.

## How it was tested

Not run yet. Each repair has its own test file, which keeps the old rule beside the new one, compares both over many steps, counts the calls, and prints a small timing (`[cost]` lines, no verdict because the laptop is shared): `test_swarm_search`, `test_bot_ground`, `test_motor_ground`, `test_scale_look`, `test_streamer_look`.

## UNTESTED

- The drawn game: no picture was drawn and no frame rate was measured with these repairs. Nothing here says that Low reaches 30 frames a second.
- Everything under "How it was tested", until this text gives results.

To measure in the drawn game: the F9 speed test on Low at 1280x720, before and after, in the start yard (standing, walking) and with 100 robots.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
