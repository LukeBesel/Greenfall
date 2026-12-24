Requested by Lucas

# On Windows the game can be started and saved again

**Please take this one first.** Without it a new player on Windows cannot start the game, and nobody's game is saved.

## What was wrong
- Steps: on Windows, start the exported game with an empty save folder and press NEW GAME. Nothing happens. With an older game: every save says "The game could not be saved. Check for free disk space."
- Cause: since c4f8c5804 (23 December) `SaveManager.write_dict` opens the finished temporary file once more to check it. GDScript keeps a hidden reference to that file until the function returns, so it is still open when it gets its real name. Windows refuses to rename an open file. Linux does not mind, so the tests there pass.
- NEW GAME writes the new profile first and stops when that fails.

## What changed
- `autoload/SaveManager.gd`, `write_dict`: the checked file is closed by hand (`back.close()`) before the rename. One line.
- New test: `tests/test_save_takes_its_place.gd`. Only Windows can fail it.

## How it was tested
On a real Windows laptop, 23 December:
- `write_dict` taken word for word out of three versions and run by itself: 4d873be9 saved 80 of 80 times, f4181369 0 of 40, f4181369 with this line 80 of 80.
- The same line in `team/playtest-saves` (which holds f4181369): 206 of 206 tests in 19 save test files pass. Without the line 74 of 206 passed.
- The exported game of f4181369 without the line: NEW GAME with an empty save folder started nothing.

## UNTESTED
- This branch itself (d7fcb7a6b plus the line, and its new test) has not run yet. It is next in line, and so is an exported game with it. The results go into `docs/PLAYTEST_REPORT.md` on `team/playtest`.
- Not played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
