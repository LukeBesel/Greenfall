# Pull request text: team/playtest-tests-gaps

**IN PROGRESS, do not merge yet.** The tests are written; none of them has run.

---

Requested by Lucas (missing tests).

**What is new**

Eight test files for places no test covered and where a fault would cost a player most: a lost world, being stuck for good, or keys that do not come back. No file of the game is changed.

- `tests/test_gap_lost_profile.gd`: profile.save and all its copies are gone. The planets are found again from their own saves, with their Cubes and the shared Parts. When the saves do not fit together nothing is guessed and no save is touched.
- `tests/test_gap_recover_planet.gd`: "Recover a planet" under Profiles gives back a planet an older profile forgot, once and whole. A save of another game is not offered, and of two saves of one planet the player picks.
- `tests/test_gap_settlement.gd`: the world's file or the profile's comes back older than the other. Parts are not paid twice and a paid drive stays.
- `tests/test_gap_islet.gd`: Lumi on land with water all round and his sled out of reach. The sled comes to him, or he is back at the pad.
- `tests/test_gap_late_ride.gd`: a ride on a late work that is cut short, taken away, saved in the middle or paused gives Lumi, his keys and the camera back.
- `tests/test_gap_mail_boat.gd`: Tidewell's mail boat gives Lumi his own way of moving back and never carries him onto land.
- `tests/test_gap_letter_grid.gd`: names picked with a controller. Every button can be reached in all languages tried, and nothing stays over the screen.
- `tests/test_gap_crew_damage.gd`: a robot with an unusable number in an older save does not cost the robots after it.

`tests/support/gap_saves.gd` is shared by the three save tests: a save folder of its own for every test, and the game put back afterwards.

**How it was tested**
- Not run yet.

**UNTESTED**
- Everything above, until the first run is in.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
