Requested by Lucas

NOT READY: the tests are asked for and have not run yet (the laptop's battery is nearly empty), and it needs a review.

# Hover-sled: its motor is silent on the still pages after a film

**What was wrong**
Verdance's ending and a planet's film at 100% can begin while Lumi rides the sled. Afterwards the game stands still behind the numbers, the credits and the look back, and with it the sled, which would have switched its motor off. The hum stayed under those pages until the player pressed Continue. Found by reading the code.

**What changed**
- `player/vehicle.gd`: the motor stops when the game is stopped and when the sled leaves the world, as the scoop's hum already does. It starts again by itself when the ride goes on.
- No new words. Saves need no migration.

**How it was tested**
Not run yet: one new test in `tests/test_hub_sites.gd`.

**UNTESTED**
- A film that begins on the sled, watched to its last page.
- The exported game with this repair, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
