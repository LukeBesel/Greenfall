Requested by Lucas

NOT READY: the tests are asked for and have not run yet (the laptop's battery is nearly empty), and it needs a review.

# Sound: a looping recording played as a single sound comes to an end

**What was wrong**
The lapping water (`lake_lap`) is a recording that loops. Five places play it as a single sound: Verdance's film at 100% (twice), each stroke of the pump in Rime's soup job, the tank of Engine Nine on Anvil while it fills (up to six times), the boat at Tidewell's wind shore, and the last scene at Rime's lake. Nothing ever ended it. The water lapped on until the game was closed, wherever Lumi went, and each new one came on top of the last. Every one also kept one of the game's 24 sound players for itself. Found by reading the code.

**What changed**
- `autoload/Audio.gd`, `play`: a stream that loops is heard once through (12 seconds) and fades out over its last 1.5. If the player gets another sound before that, the new one is left alone. In a pause the end waits, as the sound does.
- Loops that are meant to run on (`Audio.loop`, and players of their own) are as before.
- `docs/AUDIO.md`: the line that warned about it.
- No new words. Saves need no migration.

**How it was tested**
Not run yet: two new tests in `tests/test_recorded_sounds.gd`.

**UNTESTED**
- How it sounds: nobody has listened to it.
- The exported game with this repair, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
