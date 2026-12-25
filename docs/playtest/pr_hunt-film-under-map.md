Requested by Lucas

# Bloom: the Cradle's answer waits until the map and the rocket's list are closed

**What was wrong**
The map and the rocket's list do not stop the game. The Cradle's answer could begin under them. The film then took the map's camera for the game's own and gave that one back at its end: the view stood still until the next load. Found by reading the code.

**What changed**
- `systems/bloom.gd`, `_busy_story`: an open map, system map or rocket's list counts as busy (`SliceOrbit.overlay_open()`), as it already does for the Bloom Core films and the end card.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/update-one f7eff10b7 together with five other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_core_beat_overlay.gd`. Without the repair it failed: the film was free to begin under the open map.
- With the repair: `test_core_beat_overlay` 5 of 5; `test_bloom`, `test_bloom_closed_release`, `test_homeward`, `test_one_planet_ending`, `test_verdance_ending` and `test_story_scene` in one run, 90 of 90.

**Still open, not in this branch**
Two films on Rime can begin over the map in the same way: `planet/planets/rime/rime_finish.gd` (`_clear_to_start` does not ask for the map, and after 18 seconds the film begins in any case) and `planet/planets/rime/tales/long_night.gd` (`_farewell`, the 1.8 seconds before the film).

**UNTESTED**
- The whole film after the map is closed: the test asks only whether it may begin.
- The rocket's list and the system map: the same line covers them, the test uses the map.
- The exported game with this repair.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
