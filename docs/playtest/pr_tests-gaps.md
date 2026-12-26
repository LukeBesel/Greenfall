# Pull request text: team/playtest-tests-gaps

**IN PROGRESS, do not merge yet.** All seven files passed once. Three of them were changed after that and wait for their second run.

---

Requested by Lucas (missing tests).

**What is new**

Seven test files (28 tests) for places no test covered and where a fault would cost a player most: a lost world, being stuck for good, or keys that do not come back. No file of the game is changed.

- `tests/test_gap_lost_profile.gd`: profile.save and all its copies are gone. The planets are found again from their own saves, with their Cubes and the shared Parts. When the saves do not fit together nothing is guessed and no save is touched.
- `tests/test_gap_recover_planet.gd`: "Recover a planet" under Profiles gives back a planet an older profile forgot, once and whole. A save of another game is not offered, and of two saves of one planet the player picks.
- `tests/test_gap_settlement.gd`: the world's file or the profile's comes back older than the other. Parts are not paid twice and a paid drive stays.
- `tests/test_gap_islet.gd`: Lumi on land with water all round and his sled out of reach. The sled comes to him, or he is back at the pad.
- `tests/test_gap_late_ride.gd`: a ride on a late work that is cut short or taken away gives Lumi, his keys and the camera back. A save in the middle has him on the ground, and a pause leaves the keys with the ride.
- `tests/test_gap_mail_boat.gd`: Tidewell's mail boat gives Lumi his own way of moving back, stops at the shore, and lets him off on the side that is water.
- `tests/test_gap_letter_grid.gd`: names picked with a controller. Every button can be reached with the D-pad in seven languages, and nothing stays over the screen.

`tests/support/gap_saves.gd` is shared by the three save tests: a save folder of its own for every test, and the game put back afterwards.

**A fault in the game, shown by a test and not repaired here**

One robot with an empty number in an older or damaged save costs all robots after it and every bale.

- Cause: `robots/sphere/sphere_crew.gd:4577` (`from_dict`) calls `float(null)`, which stops the script in the middle of the loop. In the test, of three robots two were left, and no bale.
- By reading only: the same happens at 4564 (`dir`), 4580 (`hopper`), 4592 (`log`) and 4603 (a bale's `value`). The next save then writes the shorter crew (`planet/orbit/orbit_crews.gd:451`), so the loss stays.
- Who meets it: not new saves, `core/save_numbers.gd` cleans those as they are written. Saves from before that, and damaged ones: `SaveManager.mend` does not look at robots.
- The file belongs to another job, so the test is left out here. It is in this branch's history, commit 36ee4c7c3, `tests/test_gap_crew_damage.gd`, ready for whoever repairs it.

**How it was tested** (Windows, headless GUT, together with eleven other branches on b1e8dd474)
- Commit 635602595: lost_profile 3 of 3, recover_planet 3 of 3, settlement 4 of 4, islet 5 of 5, late_ride 4 of 4, mail_boat 3 of 3, letter_grid 6 of 6. The slowest took 8 seconds. crew_damage failed as described above.
- Reviewed by a second helper, by reading only. The review found two checks that could not fail (the way off the mail boat, the reason Tidewell is shut). Both are changed, and the late ride checks the camera and the panels once more.

**UNTESTED**
- lost_profile, mail_boat and late_ride since those changes: queued, not run.
- The tests were not tried against a game broken on purpose, so it is not shown that each of them would catch its fault.
- The drawn game, and a real controller.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
