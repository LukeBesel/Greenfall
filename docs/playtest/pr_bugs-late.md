Requested by Lucas

# Late works on Ochre, Tidewell, Rime and Anvil: repairs from a bug hunt by reading

**Not ready yet: the tests are asked for, no result so far. Needs a review.**

**What was wrong, worst first**
1. `systems/late/late_works.gd`, `_step_clear` (outside `planet/late`, a few lines): Lumi was not put before the desk when a second or third stage grew round him. The stage before is still in the tree in that frame, so the engine gives the new one another name, and the work was looked up by its name: a script error, and nobody moved. How: Hanging Gardens (Anvil), stage 1 built, stand on the front edge of the hall's floor beside the desk and buy the next stage. The old floor goes for the film, he drops to the ground, and the new floor becomes solid round him.
2. `planet/late/rime/bath_house_build.gd`, `upper`: a hole in the high terrace of the Warm House. The stone between the covered stairs and the outer wall was drawn and not solid. How: stage 3, up the covered stairs, right round their top at the outer edge: he falls through the stone to the ground, about five metres.
3. `planet/late/rime/winter_wheel.gd`, `_solid`: an invisible block on Low. The old drill bit on the base is left out on Low, its solid block was not. How: graphics on Low, walk on the base right of the steps.
4. `planet/late/ochre/long_slide.gd`, `_ribs`: the outer and inner bands of the hoops round the glass were laid the wrong way round, so from outside each hoop lacked its broad face and showed its inside.

Each repair is one commit.

**New tests** (each should fail without its repair)
- `tests/test_late_step_clear.gd` (1), `tests/test_late_shapes.gd` (2 and 3), `tests/test_late_ribs.gd` (4)

**How it was tested**
- Not run yet. Asked for: the three above, also without the repairs (`--base`), and `test_late_works test_late_ochre test_late_rime test_late_anvil`.
- Repairs 1 and 3 are already in `team/update-one` (merged up to d9a4bb742, before any test ran). So the `--base` run can only show the tests of 2 and 4 failing; `test_late_step_clear` and the drill bit's test will pass there. That these two fail without their repairs is worked out from the code, not shown by a run.

**UNTESTED**
- Everything until the run is done. The game was not played for this and nothing was looked at: the finds come from reading the code and working out the places by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
