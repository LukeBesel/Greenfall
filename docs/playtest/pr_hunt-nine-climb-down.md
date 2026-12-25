Requested by Lucas

# Engine Nine: E climbs down where the chain has to be hooked

**What was wrong**
In Anvil's Engine Nine the story asks Lumi to climb down and hook the chain. Only Q (B on a controller) let him out, and that key gives way without a word when the player has put something else on it. Then no key was left for the step. Found by reading the code.

**What changed**
- `planet/planets/anvil/engine_nine.gd`: at the mark where the chain has to be hooked, E (A) climbs down too, and the hint shows that key. Q works as before.
- No new words: the hint uses the words the cab already has. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/update-one f7eff10b7 together with five other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_anvil_engine_nine.gd`. Without the repair it failed: E blew the horn at the chain, and Lumi stayed in the cab.
- With the repair: `test_anvil_engine_nine` 16 of 16.

**UNTESTED**
- The step by hand, with keyboard and with controller, and with another action on Q.
- How the hint looks on screen.
- The exported game with this repair.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
