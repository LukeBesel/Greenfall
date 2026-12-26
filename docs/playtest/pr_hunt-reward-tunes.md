Requested by Lucas

NOT READY: the tests are asked for and have not run yet (the laptop's battery is nearly empty), and it needs a review.

# Rewards: their little tunes play again when the chosen song is out of earshot

**What was wrong**
Before Juno has her Music upgrade, a song picked at a base's CD player is heard only near it. Far away it goes on without a sound, but for the rewards a song was still on: upgrades, new robots and hex levels stayed without their tunes all over the planet, also after Continue. Found by reading the code.

**What changed**
- `systems/tunes.gd`, `heard`: whether a song can really be heard. `autoload/Audio.gd`, `can_sting`: asks that.
- No new words. Saves need no migration.

**A question for the lead:** with such a song picked there is also no other music on the rest of the planet, also after Continue, until Lumi is back at the player or picks Random songs. The settings page only says the music is softer far away. Is that wanted? This branch leaves it as it is.

**How it was tested**
Not run yet: one new test in `tests/test_landing_radio.gd`.

**UNTESTED**
- The tunes by ear.
- The exported game with this repair, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
