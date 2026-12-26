Requested by Lucas

# Verdance ending: Lumi stops where the film begins

**What was wrong**
The ending starts when Lumi comes home. With the boost or on the sled he slid on, but every shot looks at the spot where he was when it began. The last shot (11 seconds, with the title) then showed empty ground. The film comes once per save. Found by reading the code.

**What changed**
- `story/verdance_ending.gd`, `_ready`: he stands still before the film takes his place. The cut to the film camera hides the stop.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/lead 9852426c5 together with seven other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_bughunt_ending_play.gd`. Without the repair Lumi ended 5.5 m from the spot, on foot at the speed of the boost.
- With the repair: `test_bughunt_ending_play` 8 of 9, the new test and the one on the sled among the 8. The one is `test_4a_a_screen_open`, stopped by the texture warning below. Neighbouring films and screens: 52 of 52 (`test_verdance_ending`, `test_one_planet_ending`, `test_core_beat_overlay`, `test_hud_under_screens`, `test_story_scene`, `test_screen_input`).
- A test that builds the trash can stop at a warning about a texture id of the models `covered_car`, `lubricant_spray` and `cement_bag`. That warning is known on this laptop, also without any repair.

**UNTESTED**
- On the sled at full speed: only calculated (20 to 100 m).
- Nobody has looked at the last shot with the repair.
- The exported game with this repair.
- This branch alone on the newest team/lead: the files it changes are the same there as in the version tested.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
