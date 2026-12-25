Requested by Lucas

NOT READY: the tests are asked for and have not run yet (the laptop's battery is nearly empty), and it needs a review.

# Town party and gramophone window: the waltz follows the Music slider

**What was wrong**
At a town's party and at Bellford's gramophone window a waltz takes the place of the game's music for some seconds. It was set as a sound effect: heard with Music at 0%, and with Sound effects at 0% the music faded out and nothing came instead. The jukebox plays the same waltz and does it right. Found by reading the code.

**What changed**
- `story/town_evenings.gd` and `planet/bellford/street_scene.gd`: the waltz plays where the jukebox's does. By the numbers it is as loud as before at the levels a new game starts with.
- No new words. Saves need no migration.

`team/playtest-bugs-story` changes another line of `story/town_evenings.gd`.

**How it was tested**
Not run yet: one new test in `tests/test_fun_parties.gd` (the party; the window has the same line).

**UNTESTED**
- The gramophone window: changed in the same way, no test for it.
- The exported game with this repair, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
