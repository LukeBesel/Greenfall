Requested by Lucas

# Late works on Ochre, Tidewell, Rime and Anvil: repairs from a bug hunt by reading

**Not ready yet: the tests are asked for, no result so far. Needs a review.**

**What was wrong, worst first**
1. `systems/late/late_works.gd`, `_step_clear` (outside `planet/late`, five lines): Lumi was not put before the desk when a second or third stage grew round him. The stage before is still in the tree in that frame, so the engine gives the new one another name, and the work was looked up by its name: a script error, and nobody moved. How: Hanging Gardens (Anvil), stage 1 built, stand on the front edge of the hall's floor at the desk and buy the next stage. The old floor goes for the film, he drops to the ground, and the new floor becomes solid round him.

**How it was tested**
- Not run yet. Asked for: see below.

**UNTESTED**
- Everything until the run is done. The game was not played for this; looks were not seen.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
