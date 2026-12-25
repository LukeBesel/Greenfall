Requested by Lucas

NOT READY: the tests are asked for and have not run yet (the laptop's battery is nearly empty), and it needs a review.

# Sound: a menu that stops the game is heard every time, and at once

**What was wrong**
Two equal sounds need a small gap between them, and the clock for that stood still while the game was stopped. So each sound was heard once in a pause and never again: in Settings the volume sliders fell silent after the first step, as if they did nothing, photo mode never had a shutter, and in the dive to Tidewell's lost ferry the winch ticked once. Also, a sound a screen plays in the very moment it stops the game was held with the world and came when the screen was closed (photo mode, the sea chart, the splash of that dive). Found by reading the code.

**What changed**
- `autoload/Audio.gd`, `_process`: the clock runs on in a pause. (When a film is paused it still stands still.)
- `play`: looks first whether the game has just been stopped. Then the sound is the screen's own.
- No new words. Saves need no migration.

**How it was tested**
Not run yet: two new tests in `tests/test_pause_audio.gd`.

**UNTESTED**
- Photo mode, the sea chart and the sliders by ear.
- The exported game with this repair, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
