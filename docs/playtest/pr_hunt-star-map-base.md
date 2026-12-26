Requested by Lucas

# Juno: her keys do nothing on the base map that belongs to the star map

**What was wrong**
Star map, zoom in on the planet Lumi is on, "Choose a base", then G or J. The base map closed, the star map came back under the new page, and after closing that page it stood there without a mouse pointer. Esc healed it. Found by reading the code.

**What changed**
- `ui/juno_hub.gd`, `_over_map`: her keys are ignored while the game is stopped. Only the star map's own base map stops it.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/lead 9852426c5 together with seven other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_overlay_keys.gd`. Without the repair G closed the base map.
- With the repair: `test_overlay_keys` 20 of 21, the new test among the 20. The one is `test_double_tap_w_boosts_and_small_steps_do_not`, stopped by the texture warning below. Neighbouring films and screens: 52 of 52 (`test_verdance_ending`, `test_one_planet_ending`, `test_core_beat_overlay`, `test_hud_under_screens`, `test_story_scene`, `test_screen_input`).
- A test that builds the trash can stop at a warning about a texture id of the models `covered_car`, `lubricant_spray` and `cement_bag`. That warning is known on this laptop, also without any repair.

**UNTESTED**
- J instead of G: the same line of code, no test of its own.
- The exported game with this repair.
- This branch alone on the newest team/lead: the files it changes are the same there as in the version tested.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
