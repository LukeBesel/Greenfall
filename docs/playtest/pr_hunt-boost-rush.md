Requested by Lucas

NOT READY: the tests are asked for and have not run yet (the laptop's battery is nearly empty), and it needs a review.

# Boost: its rush of air ends when Lumi sits down at a machine

**What was wrong**
Press E at a run, in the middle of the boost, at one of Anvil's machines or a late ride: Lumi is put in the seat and switched off, and with him the ticks that fade the boost's sound. The rush of air stayed on until he got off again, often for minutes. Found by reading the code.

**What changed**
- `player/patch.gd`, `_notification`: when he is switched off, stopped or leaves the world, the rush ends. After a pause in the middle of a boost it goes on where it was.
- No new words. Saves need no migration.

**How it was tested**
Not run yet: one new test in `tests/test_boost_charge.gd`.

**UNTESTED**
- Getting into Engine Nine or on a late ride at a run.
- The exported game with this repair, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
