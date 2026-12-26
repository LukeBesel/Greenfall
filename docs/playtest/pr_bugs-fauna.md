Requested by Lucas

Six bugs in the animals, found by reading, repaired at their cause, each with a test. Reviewed by a second helper. The tests passed before the review; for the state after it they are asked for, no result yet. That they fail without the repairs has not been run yet either.

**What was wrong, and what a player gets now**

1. **Animals never counted as seen.** An animal's place is kept in its base's own frame, but the camera was asked about it as if it were a place in the world. On a globe that point lies near the planet's middle. So walking up to an animal, or taking its picture, did not fill in its Codex page or its photo. Now it does.
2. **Circling birds hung in the air, and animals that should leave stayed.** The clock of a soaring or leaving animal was turned back each frame by as much as it was put on. Cranes hung on one spot in the sky; ducks, fish and fireflies whose time was over stayed where they were; birds climbed for ever, and nothing came back for them.
3. **A scared flock landed inside houses.** When the first bird chose a roof or a lamp post, the others came down on the ground under it, several on one spot. Each bird now has its own free landing place. When there is none at all, a scared bird flies away and comes back a little later.
4. **The cat that adopts Lumi stood at every base of every planet.** The game says "She lives at this base now." Now that is true. A cat from an older save settles at the first awake base with cats that Lumi comes to (its record does not say where he met her).
5. **Animals ran and walked through walls.** Only the end of a walk was looked at. A scared deer ran through a house, its herd after it, and a cat followed Lumi through one.
6. **Birds kept sitting in the air** when their lamp post or roof was gone after a repair. They now fly to another place.

**Files:** `fauna/fauna.gd`, `fauna/fauna_life.gd`, `fauna/fauna_space.gd`, `fauna/planets/ochre_life.gd`, new test `tests/test_bughunt_animals.gd`.

**Saves:** the record of the adopted cat has two new fields, `planet` and `base`. Old saves load as before.

**How tested**

Before the review: commit `c894465c8`, merged together with ten other branches of the team onto `0fcf2fc52`; import ended with 0. 119 tests, 0 failed:

- `test_bughunt_animals` 13 (new), `test_fauna` 17, `test_fauna_life` 28, `test_fauna_native` 13, `test_fauna_space` 18, `test_fauna_arrival` 8, `test_fauna_rime` 6, `test_ochre_animals` 6, `test_tidewell_animals` 6, `test_v6qa` 3, `test_every_test_loads` 1.

A first review, by reading only, found five weak places (birds flickering with no room to land, sandgrouse and young animals running against a wall, a crane that vanished too early, an owl landing in the air). They were repaired in `c894465c8`.

The second review read that version too and merged `team/update-one` `b54dbc967` (its own animal changes: searches that do not run in every frame, bird seats that ship with the game, no beds on streets). One conflict, two new functions at the same place in `fauna/fauna_space.gd`; both stay. Nothing is repaired twice. It changed four small things:

- An older save's cat does not settle at a base that still sleeps (new test).
- Sightings and their notices wait for every film, not only for the opening. At the bases they work for the first time now, so a film with animals in the picture would have shown them (test extended).
- A sandgrouse behind a wall looks for its way every 0.4 s, not in every frame (new test).
- A cat that is cornered while Lumi rushes past does not search in every frame.

Asked for on the merged version, no result yet: `test_bughunt_animals` (now 15), `test_fauna`, `test_fauna_life`, `test_fauna_native`, `test_fauna_space`, `test_fauna_arrival`, `test_fauna_rime`, `test_ochre_animals`, `test_tidewell_animals`, `test_v6qa`, `test_every_test_loads`.

**Follow-up (job G6, on top of `f58f42088`)**

7. **Sleeping animals lay inside each other**, seen with two seals near Drill Camp. Animals were kept apart by their girth only, but a seal is 1.4 m long and 0.5 m broad. A sleeper now needs room for its whole body, measured on the model that is drawn: when it picks a bed, when it lies down there, and when a young one lies down by its mother. If there is none it stays up a little and looks again. Nobody pushes a sleeper along any more. Penguins still huddle, birds on perches and ducks on the water are as before.
8. **The arctic fox was almost plain white by day.** Its new sculpted body (PR 437) has a painted coat with a black nose, brown eyes and darker ears, but Rime laid a thick pale colour over it. That colour is now thin (`data/planets/rime/fauna.json`, one line; no model or texture was changed). Its legs are as pale as its body, as painted: darker legs need a new skin.
9. **Flat beige patches with sharp edges on the ice** were slicks of dirty foam: every polluted lake cell gets floating junk, also where the lake is a sheet of ice. On Rime none of that decoration lies on the ice now, no reeds and lily pads grow through it and no fish jump out of it. Rocks stay where they were. Other planets are unchanged. The real trash on the lakes (`SphereField`, up to 22 pieces a cell) stays: it is what the Skimmer collects and what the lake's percentage counts, so a lake can be cleaned as before.

Files: `fauna/fauna.gd`, `fauna_life.gd`, `fauna_space.gd`, `fauna_rig.gd`, `fauna/planets/rime_life.gd`, `data/planets/rime/fauna.json`, `planet/sites/sphere_water.gd`, `planet/sites/water_life.gd`.

New tests: five in `test_bughunt_animals` (seals, a group of each of eight species from all five planets, a fawn, a fawn without room, no pushing), one in `test_fauna_rime`, one in `test_sphere_water_look`. Asked for, no result yet.

Reviewed by a second helper, by reading. One thing changed: a young one that had no room beside its sleeping mother looked for it in every frame; now every 0.4 s (new test). WREN's line for the first clean lake already has its own words on Rime ("The ice is clear here, Lumi. I can see all the way down.", `data/planet_words.json`, translated), so nothing was added there. Left as it is: his line about the Skimmer says on Rime that the lakes "have open water too", which does not fit a sheet of ice.

How to look at it (nobody has yet): start on Rime (`--orbit --orbit-planet=rime`), which begins at Drill Camp, with `--life-clean=9,5 --fauna-dense --fauna-tour=PREFIX --fauna-tour-list="arctic_fox,seal:asleep,reindeer:asleep" --fauna-tour-times=0.5,0.0`: it saves a play view and a close view of each at noon and at midnight. By hand: the clean snow round Drill Camp at noon for the fox, the shore there at night for the seals, and a still polluted lake for the ice.

**UNTESTED**
- The follow-up in the drawn game. The fox was only judged in a small drawing made outside the game from its model, its skin and the shader's rules.

- The new tests on the version before the repairs (they should fail there). That run was asked for but has not taken place: `test.sh bugs-fauna --base test_bughunt_animals`.
- The version after the review and the merge, until the tests above are through.
- The drawn game: nobody has looked at the animals on the screen yet (flight, landing, walking round walls).
- Time per frame, not measured. By reading: a walking animal asks the physics for one ray every half a metre or at a sharp turn, so 90 animals need about one ray a frame. One that starts to flee asks for one or two, and for up to about 40 when there are walls all round it, then once a second at most (a penguin with Lumi right beside it looks in every frame, as before). A flock that is scared up looks for up to eight landing places a bird, in one frame.
- An older save gets a row of "New sighting" notices, four seconds apart, the first time Lumi walks among the animals of a base: none of them had counted.
- No test of its own: the young ones that stop at a wall on the way to their mother, and the pause of an animal that is cornered.
- Sound and other languages (no text was changed).

🤖 Generated with [Claude Code](https://claude.com/claude-code)
