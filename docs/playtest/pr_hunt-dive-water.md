Requested by Lucas

NOT READY: the tests are asked for and have not run yet (the laptop's battery is nearly empty), and it needs a review.

# Tidewell, the lost ferry: the sea is heard under the water glass

**What was wrong**
The look down at the sunken ferry stops the game, and `Audio.loop()` starts nothing while the game stands still. The recording made for this scene (`tw_lost_under`) was never heard: every dive, some minutes long, was silent apart from the hook and the winch. Found by reading the code.

**What changed**
- `planet/planets/tidewell/lost_dive.gd`: the sea has a player of its own, which begins when the dive does and ends when Lumi looks up.
- No new words. Saves need no migration.

The splash of going in is repaired by `team/playtest-hunt-pause-sounds`. Without that branch it is still heard on coming up.

**How it was tested**
Not run yet: one new test in `tests/test_tidewell_lost.gd`.

**UNTESTED**
- Whether the level fits: it plays as it was mixed, nobody has listened to it.
- The exported game with this repair, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
