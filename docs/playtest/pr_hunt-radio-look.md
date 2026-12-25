Requested by Lucas

# Old radio: a second E during the look at the sky does not leave the lens view on

**What was wrong**
The old radio lifts the view to the sky for some seconds. E again in that time began a second look, which took the first one's lens view for the player's own and gave it back at the end. The lens view stayed on. Found by reading the code.

**What changed**
- `story/eggs.gd`, `_look_up`: does nothing while a look is still on.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/update-one f7eff10b7 together with five other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_overlay_keys.gd`. Without the repair it failed: the lens view was still on after both looks were over.
- With the repair: the new test passes; `test_overlay_keys` 21 of 22. The one is `test_double_tap_w_boosts_and_small_steps_do_not`, stopped by the texture warning below. `test_eggs2` 17 of 17.
- A test that builds the trash can stop at a warning about a texture id of the models `covered_car`, `lubricant_spray` and `cement_bag`. That warning is known on this laptop, also without any repair.

**UNTESTED**
- E twice at the radio itself: the test calls the look directly.
- The exported game with this repair.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
