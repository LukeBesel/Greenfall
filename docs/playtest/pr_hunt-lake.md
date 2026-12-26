Requested by Lucas

# Rime skating: a round that ends no longer asks for a line it has just taken away

**What was wrong**
On the card step "Read the ice" a round ends when its right line is cut, and the two wrong lines are taken away. If one of them counted as the line under Lumi in that moment, the same tick looked it up again. In the editor that is one red error line and one lost tick. In the exported game it may close the game (not tried). Up to a minute of play would be lost. Found by reading the code.

**What changed**
- `planet/planets/rime/tales/lake.gd`, `_drop_line`: a line that is taken away is no longer remembered as the one under him.
- New test file `tests/test_rime_skating_round_ends.gd` (six tests: a round ends in whatever order its line was cut, and a save that hung goes on), and one more check in `tests/test_rime_lake.gd`.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/lead 9852426c5 together with seven other small repairs, `team/playtest-hunt-*`)
- Without the repair `test_rime_lake` failed in its first case (round 1, first stretch), and 2 of the 6 new tests failed.
- With the repair: `test_rime_lake` 22 of 22, `test_rime_skating_round_ends` 6 of 6, `test_profiles` 26 of 26. All passed.
- A test that builds the trash can stop at a warning about a texture id of the models `covered_car`, `lubricant_spray` and `cement_bag`. That warning is known on this laptop, also without any repair.

**UNTESTED**
- Whether the exported game really closed there.
- Nobody has skated this by hand with the repair.
- The exported game with this repair.
- This branch alone on the newest team/lead: the files it changes are the same there as in the version tested.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
