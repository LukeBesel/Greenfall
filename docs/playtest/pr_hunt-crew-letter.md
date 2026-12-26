Requested by Lucas

# Crew finds: the last find's letter waits for a quiet moment and is not lost

**What was wrong**
On Rime, four seconds after the last thing the robots turn up, a letter opens by itself. It opened over the map or the workbench too. Behind the Codex it could not be seen, the first Esc closed it unread, and it never came back. Closing the game in those four seconds lost it as well. Found by reading the code.

**What changed**
- `story/crew_finds.gd`, `_open_letter`: it waits until no screen, film or flight is on, as the letter for a planet's treasures already does.
- `setup`: if everything is found and the letter was never shown, it comes after the next load.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/lead 9852426c5 together with seven other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_bughunt_letter_screens.gd`. Without the repair it failed: the letter opened over the map, counted as read, and did not come again.
- With the repair: `test_bughunt_letter_screens` 3 of 3, `test_crew_finds` 3 of 4. The one is `test_uncovered_kept_and_the_same_after_a_reload`, stopped by the texture warning below.
- A test that builds the trash can stop at a warning about a texture id of the models `covered_car`, `lubricant_spray` and `cement_bag`. That warning is known on this laptop, also without any repair.

**UNTESTED**
- The letter after the next load: written, no test for it.
- Behind the Codex: only read in the code, the test uses the map.
- The exported game with this repair.
- This branch alone on the newest team/lead: the files it changes are the same there as in the version tested.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
