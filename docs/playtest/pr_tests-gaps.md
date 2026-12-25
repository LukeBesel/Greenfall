# Pull request text: team/playtest-tests-gaps

**IN PROGRESS, do not merge yet.** The tests are written and reviewed; none of them has run.

---

Requested by Lucas (missing tests).

**What is new**

Test files for places no test covered and where a fault would cost a player most: a lost world, being stuck for good, or keys that do not come back. No file of the game is changed.

- `tests/test_gap_lost_profile.gd`: profile.save and all its copies are gone. The planets are found again from their own saves, with their Cubes and the shared Parts. When the saves do not fit together nothing is guessed and no save is touched.
- `tests/test_gap_recover_planet.gd`: "Recover a planet" under Profiles gives back a planet an older profile forgot, once and whole. A save of another game is not offered, and of two saves of one planet the player picks.
- `tests/test_gap_settlement.gd`: the world's file or the profile's comes back older than the other. Parts are not paid twice and a paid drive stays.
- `tests/test_gap_islet.gd`: Lumi on land with water all round and his sled out of reach. The sled comes to him, or he is back at the pad.
- `tests/test_gap_late_ride.gd`: a ride on a late work that is cut short or taken away gives Lumi, his keys and the camera back. A save in the middle has him on the ground, and a pause leaves the keys with the ride.
- `tests/test_gap_mail_boat.gd`: Tidewell's mail boat gives Lumi his own way of moving back, stops at the shore, and lets him off on the side that is water.
- `tests/test_gap_letter_grid.gd`: names picked with a controller. Every button can be reached with the D-pad in seven languages, and nothing stays over the screen.
- `tests/test_gap_crew_damage.gd`: a robot with an unusable number in an older save. By reading the code this one fails; see below. It is here only for the first run.

`tests/support/gap_saves.gd` is shared by the three save tests: a save folder of its own for every test, and the game put back afterwards.

**A fault in the game, found by reading and not repaired here**

`robots/sphere/sphere_crew.gd:4562-4611` (`from_dict`): `float(null)` stops the script, so one robot with an empty number (`hopper`, `heading`, `dir`, `log`) costs all robots after it and every bale. New saves are safe since `core/save_numbers.gd` cleans them as they are written. Saves from before that, and damaged ones, are not: `SaveManager.mend` does not look at robots. The file belongs to another job.

**How it was tested**
- Not run yet.
- Reviewed by a second helper, by reading only. The review found two checks that could not fail (the way off the mail boat, the reason Tidewell is shut); both are changed.

**UNTESTED**
- Everything above, until the first run is in.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
