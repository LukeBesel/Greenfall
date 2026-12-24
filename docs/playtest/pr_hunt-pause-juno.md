Requested by Lucas

# Pause: Juno's tabs close before the pause menu opens

**What was wrong**
With a controller: open Juno's Robots page and press Start. The pause menu opened under her tabs. One pull of a trigger laid the Goals page over it, and B then let the game run on while the pause menu was still up. A controller that lost its connection on that page did the same. Found by reading the code.

**What changed**
- `scenes/slice_orbit.gd`, `_pause`: Juno is closed first. After Resume the camera is behind Lumi again, as after B.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/lead 9852426c5 together with seven other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_bughunt_keys.gd`, with Start and with a lost controller. Without the repair both failed.
- With the repair: `test_bughunt_keys` 16 of 17, the new test among the 16. The one is `test_g_at_the_workbench_pins_and_opens_no_goals`, stopped by the texture warning below.
- A test that builds the trash can stop at a warning about a texture id of the models `covered_car`, `lubricant_spray` and `cement_bag`. That warning is known on this laptop, also without any repair.

**UNTESTED**
- By hand with a real controller.
- The exported game with this repair.
- This branch alone on the newest team/lead: the files it changes are the same there as in the version tested.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
