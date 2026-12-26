Requested by Lucas

# Map: it stays shut during a rocket flight

**What was wrong**
Tab (Y on a controller) opened the map during a flight. Its globe hangs at Lumi, who flies with the ship, so only a dot and the cards were left. By the code, at the launch home the map could also lie over the ending film. Found by reading the code.

**What changed**
- `planet/orbit_layers.gd`, `open_survey`: not during a flight or the launch home.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/lead 9852426c5 together with seven other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_overlay_keys.gd`. Without the repair the map opened in both cases.
- With the repair: `test_overlay_keys` 20 of 21, the new test among the 20. The one is `test_double_tap_w_boosts_and_small_steps_do_not`, stopped by the texture warning below. Neighbouring films and screens: 52 of 52 (`test_verdance_ending`, `test_one_planet_ending`, `test_core_beat_overlay`, `test_hud_under_screens`, `test_story_scene`, `test_screen_input`).
- A test that builds the trash can stop at a warning about a texture id of the models `covered_car`, `lubricant_spray` and `cement_bag`. That warning is known on this laptop, also without any repair.

**UNTESTED**
- In a real flight: the test only sets the flags of a flight.
- The exported game with this repair.
- This branch alone on the newest team/lead: the files it changes are the same there as in the version tested.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
