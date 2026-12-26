Requested by Lucas

# Tidewell, the morning after the big wind: what Lumi does there waits for the map to close

Not READY yet: the tests are asked for and have no result. Needs a review.

**What was wrong**
After the storm Lumi lifts six things out of the sand, one to three seconds each, and in the evening hangs Ruth's lantern on the storm board, about seven seconds. The map can be opened in that time and does not stop the game. When Lumi was done, his controls came back under the open map, and the page of the crate, the boat or the log book opened on top of it. Putting the page away gave the controls back under the map once more. Juno's goals page is open to the same thing. Found by reading the code.

To see it: on the beach use a thing, and press the map's key at once.

**What changed**
- `planet/planets/tidewell/wind_shore.gd`: `_take` and `hang_lantern` wait until no other screen or film is on before the controls come back and the page opens. The find and the lantern are saved before that wait, so nothing is lost if the game is closed there.
- No new words. Saves need no migration.

**How it was tested**
- Two new tests in `tests/test_tidewell_wind.gd`: `test_what_he_lifts_waits_for_the_map_to_close` and `test_he_hangs_the_lantern_up_and_waits_for_the_map_to_close`. No result yet, with or without the repair.

**UNTESTED**
- The drawn game with the real map: the tests use a stand-in for the screen.
- Juno's goals page: only read in the code.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
