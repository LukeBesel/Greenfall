Requested by Lucas

NOT READY: the tests are asked for and have not run yet (the laptop's battery is nearly empty), and it needs a review.

# Sound: motors and other loops end when their world is left

**What was wrong**
The hover-sled, Tidewell's mail boat, the boost and Rime's sliding ice blocks send their loop's level to `Audio.loop` frame by frame, and a 0 when they stop. With Esc and Quit nobody sent the 0: the pause let go of the sound and the old world was switched off in the same moment. The motor hummed on over the title and through the next game, until Lumi used the same thing again. Found by reading the code.

**What changed**
- `autoload/Audio.gd`, `_process`: when loading begins or ends, all of these loops stop. Whatever is still there asks for its loop again in the next frame.
- No new words. Saves need no migration.

Belongs with `team/playtest-hunt-sled-hum` and `team/playtest-hunt-boost-rush`, which are about the same loops while the world stays. Each works alone.

**How it was tested**
Not run yet: new file `tests/test_loops_left.gd`: the sled's motor and the boat's engine through pause and quit, and a loop that is still wanted.

**UNTESTED**
- Quitting by hand on the sled, at the wheel and in the middle of a boost.
- The exported game with this repair, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
