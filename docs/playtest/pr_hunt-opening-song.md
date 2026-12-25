Requested by Lucas

NOT READY: the tests are asked for and have not run yet (the laptop's battery is nearly empty), and it needs a review.

# Opening film watched again: its song plays to the end while the first CD is still on

**What was wrong**
The opening can be watched again from the pause menu near the landing pod. While the first CD plays for the first time, its turn was not over for the player of songs: three seconds into the film the film's song faded out, and the rest ran without music. Rare. Found by reading the code.

**What changed**
- `audio/tunes_director.gd`, `intro_start`: the first CD's turn ends when the film begins.
- No new words. Saves need no migration.

**How it was tested**
Not run yet: one new test in `tests/test_tunes.gd`.

**UNTESTED**
- The film watched again by hand in that moment.
- The exported game with this repair, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
