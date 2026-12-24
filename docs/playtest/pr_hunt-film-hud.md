Requested by Lucas

# Films: the HUD comes back when a film ends behind the pause menu

**What was wrong**
With a controller, during a story film: the battery dies, the pause menu opens over the film, and the film ends behind it. After Resume, Lumi could walk, but the cubes, the goal card, the tools and the prompts were gone until the map was opened and closed. Found by reading the code.

**What changed**
- `story/cine.gd`, `_restore`: the HUD is given back also when a menu is open. It hides its own content until the menu closes (`HUD._on_modal`).
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/lead 9852426c5 together with seven other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_cine_keys.gd`. Without the repair it failed: "the HUD is back".
- With the repair: `test_cine_keys` 5 of 5. All passed. Neighbouring films and screens: 52 of 52 (`test_verdance_ending`, `test_one_planet_ending`, `test_core_beat_overlay`, `test_hud_under_screens`, `test_story_scene`, `test_screen_input`).
- A test that builds the trash can stop at a warning about a texture id of the models `covered_car`, `lubricant_spray` and `cement_bag`. That warning is known on this laptop, also without any repair.

**UNTESTED**
- By hand with a real controller.
- The film still runs on behind the menu, so the player misses it. Not changed.
- The exported game with this repair.
- This branch alone on the newest team/lead: the files it changes are the same there as in the version tested.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
