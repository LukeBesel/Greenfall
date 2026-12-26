Requested by Lucas

# Ark Bridge: a planet that cannot be read no longer leaves the screen up for good

**What was wrong**
After the ending of all five planets: Pause, Ark Bridge, Travel to a planet whose save and backup are both unreadable. The screen stayed, the game stood still behind it, and Esc, B and Back did nothing. It needs two damaged files, so it is very rare. Found by reading the code.

**What changed**
- `ui/ark_bridge.gd`, `_travel`: when `switch_world` says no, the bridge closes and Lumi stays where he is.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/lead 9852426c5 together with seven other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_profiles.gd`. Without the repair it failed: the game stayed paused and the screen stayed up.
- With the repair: `test_rime_lake` 22 of 22, `test_rime_skating_round_ends` 6 of 6, `test_profiles` 26 of 26. All passed.
- A test that builds the trash can stop at a warning about a texture id of the models `covered_car`, `lubricant_spray` and `cement_bag`. That warning is known on this laptop, also without any repair.

**UNTESTED**
- By hand, with really damaged files.
- The message about the damaged save still says "a new game has started", which is not true here. Not changed.
- The exported game with this repair.
- This branch alone on the newest team/lead: the files it changes are the same there as in the version tested.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
