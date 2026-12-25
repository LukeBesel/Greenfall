Requested by Lucas

NOT READY: the tests have not run yet, and it needs a review.

# Rime: repairs from a read through its chapters, land and bases

**What was wrong**
1. The hall of ice, the boards with a melt hole. A block that lies in the hole goes down for 0.7 seconds. If the bell ("take back the last push") or the sign ("start this board again") was used in that time, the block came back and was hidden a moment later: an ice block nobody could see stood on the board, solid, until the board was laid again.

**What changed**
1. `planet/planets/rime/tales/hall.gd`: the block that is taken back stops going down.
- No new words. Saves need no migration.

**How it was tested**
Not run yet. New tests:
- `tests/test_rime_hall.gd`: `test_a_block_called_back_while_it_sinks_stays_in_sight`

**UNTESTED**
- The exported game with these repairs, and the game played by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
