Requested by Lucas

Six bugs in the animals, found by reading, repaired at their cause, each with a test. The tests pass with the repairs. That they fail without them has not been run yet.

**What was wrong, and what a player gets now**

1. **Animals never counted as seen.** An animal's place is kept in its base's own frame, but the camera was asked about it as if it were a place in the world. On a globe that point lies near the planet's middle. So walking up to an animal, or taking its picture, did not fill in its Codex page or its photo. Now it does.
2. **Circling birds hung in the air, and animals that should leave stayed.** The clock of a soaring or leaving animal was turned back each frame by as much as it was put on. Cranes hung on one spot in the sky; ducks, fish and fireflies whose time was over stayed where they were; birds climbed for ever, and nothing came back for them.
3. **A scared flock landed inside houses.** When the first bird chose a roof or a lamp post, the others came down on the ground under it, several on one spot. Each bird now has its own free landing place. When there is none at all, a scared bird flies away and comes back a little later.
4. **The cat that adopts Lumi stood at every base of every planet.** The game says "She lives at this base now." Now that is true. A cat from an older save settles at the first base with cats that Lumi comes to.
5. **Animals ran and walked through walls.** Only the end of a walk was looked at. A scared deer ran through a house, its herd after it, and a cat followed Lumi through one.
6. **Birds kept sitting in the air** when their lamp post or roof was gone after a repair. They now fly to another place.

**Files:** `fauna/fauna.gd`, `fauna/fauna_life.gd`, `fauna/fauna_space.gd`, `fauna/planets/ochre_life.gd`, new test `tests/test_bughunt_animals.gd`.

**Saves:** the record of the adopted cat has two new fields, `planet` and `base`. Old saves load as before.

**How tested**

Commit `c894465c8`, merged together with ten other branches of the team onto `0fcf2fc52`; import ended with 0. 119 tests, 0 failed:

- `test_bughunt_animals` 13 (new), `test_fauna` 17, `test_fauna_life` 28, `test_fauna_native` 13, `test_fauna_space` 18, `test_fauna_arrival` 8, `test_fauna_rime` 6, `test_ochre_animals` 6, `test_tidewell_animals` 6, `test_v6qa` 3, `test_every_test_loads` 1.

Reviewed by a second helper, by reading only. It found five weak places (birds flickering with no room to land, sandgrouse and young animals running against a wall, a crane that vanished too early, an owl landing in the air). They are repaired in `c894465c8`; the repaired version has not been reviewed again.

**UNTESTED**

- The new tests on the version before the repairs (they should fail there). That run was asked for but has not taken place: `test.sh bugs-fauna --base test_bughunt_animals`.
- This branch alone: the tests ran only together with the other branches.
- The drawn game: nobody has looked at the animals on the screen yet (flight, landing, walking round walls).
- Time per frame. A walking animal now asks the physics for one ray every half a metre; one that starts to flee asks for a few, and up to about 30 when there are walls all round it (then once a second at most). Not measured.
- No test of its own: the sandgrouse, the young ones that follow their mother, and the pause of an animal that is cornered.
- Sound and other languages (no text was changed).

🤖 Generated with [Claude Code](https://claude.com/claude-code)
