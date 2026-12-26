Requested by Lucas

# Tidewell, the morning after the big wind: what Lumi does there waits for the map to close

The first part is merged. The review's part on top is new: its tests are asked for and have no result yet.
Reviewed by a second helper.

**What was wrong**
After the storm Lumi lifts six things out of the sand, one to three seconds each, and in the evening hangs Ruth's lantern on the storm board, about seven seconds. The map can be opened in that time and does not stop the game. When Lumi was done, the page of the crate, the boat or the log book opened on top of the map. Found by reading the code.

To see it: on the beach use a thing, and press the map's key at once.

**What changed**
- `planet/planets/tidewell/wind_shore.gd`: `_take` and `hang_lantern` wait until no other screen or film is on before the controls come back and the page opens. The find and the lantern are saved before that wait, so nothing is lost if the game is closed there.
- No new words. Saves need no migration.

**What the review added**
- `story/story_scene.gd`: two small helpers, `taken(world)` and `await screen_free(node, world)`: a menu, the map, Juno's pages or a film is up. The wait ends with its node.
- `wind_shore.gd` also waits for Juno's robots page and for a flight: both were left out, and the page opened on top of the robots' page.
- The same fault in five other places, repaired the same way:
  - Tidewell, North Quay (`tide_band.gd`): the letter behind the deck chair, about a second after the press.
  - Rime (`tales/hall.gd`, `tales/tracks.gd`, `tales/long_night.gd`): the page after the last scene. The picture fades back in for 0.65 s, and a second Esc in that time opens the pause menu. The page lay on top, and putting it away let the game run on under the menu.
  - Rime, Relay Ridge (`jobs/memos.gd`): a memo came in while the map was up.
- Looked at and left alone: Anvil's two last films (`foundry_trail.gd stage_free`), the letters of the last treasure and of the last crew find already wait, and Lumi stands still under the map after the workbench repair. Ochre has no such page.

**How it was tested**
- `test_tidewell_wind`: 19 tests, 0 failed, on the merged first part.
- New with the review, no result yet: one test each in `test_tidewell_wind`, `test_tidewell_band`, `test_rime_hall` and `test_rime_job_memos`.

**UNTESTED**
- The drawn game with the real map: the tests use a stand-in for the screens.
- `tracks.gd` and `long_night.gd` have the hall's line but no test of their own.
- If the player leaves for another planet or quits while a page waits, the find counts and the page is not shown again.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
