Requested by Lucas

# Ochre: the last scene over Juno's page, lights before their beam, a tray over the empty pad, a marker without a road

**What was wrong** (all four found by reading the code)
1. Whoever planted the last plant at the truck stop and opened Juno's Robots page within the next second and a half got the last scene of Ochre under that page. The page and the film each put the camera, the display and the controls back when they end, one over the other.
2. In Sam's light line at Mirror Field, the garden pump's lamp burned and the glass wheel's colours lay on the sand from the first visit on, before any beam had got there.
3. Lumi carries the sand tray or a glass bell (the glass oven) and the firewood (B shift's kettle) over his head. Aboard the rocket he is hidden, but what he carried hung in the air over the pad for as long as he was near.
4. In an old save whose ground does not have the roads of the last order, the loads and drives count as done. The card still shows each of these steps for a moment and asked for a place on a road that is not there: script errors, and no telling where the marker stood.

**What changed**
- `planet/planets/ochre/ochre_last_haul.gd`, `_may_film()`: the last scene waits while Juno's page is open.
- `planet/planets/ochre/moments/ochre_moment_mirrors.gd`, `_show_ends()`: a row whose beam has not come yet is dark.
- `planet/planets/ochre/moments/ochre_moment_bells.gd` and `ochre_moment_camps.gd`: what he carries is hidden while he is.
- `planet/planets/ochre/ochre_last_haul.gd`, `_mark()`: without the roads there is no marker for these steps.
- New tests in `test_ochre_last_haul` (2), `test_ochre_moment_mirrors` (1), `test_ochre_moment_bells` (1), `test_ochre_moment_camps` (1).

**Reviewed by a second helper**, who read every changed line and added, after the merge into `team/update-one`:
- A game closed in the last scene and continued: the scene began behind the loading screen, because the world runs there already, and its beginning went by unseen. `_may_film()` waits for `Loader` too.
- The last scene and the lamp switch's film (`ochre_lamp_switch.gd`) take Lumi's controls, so nobody can walk or drive in them, but he only brakes: from the boost or the sled he slid through the picture and stood somewhere else afterwards. Both call `StoryScene.stand_still` now, as the Bloom Core films do.
- The firewood followed Lumi's body, but on the way into the rocket and out of it only his model moves (1.5 seconds): the wood stood in the air beside the ship. It rides on the model now, as the tray and the bell do.
- New tests: `test_ochre_last_haul` (2), `test_ochre_lamps` (1), `test_ochre_moment_camps` (1).

- No new words. Saves need no migration.

**How it was tested**
- Before the review, together with three other branches on `team/update-one` 6f32fbec2: 56 tests, 0 failed: `test_ochre_last_haul` 12, `test_ochre_moment_mirrors` 11, `test_ochre_moment_bells` 11, `test_ochre_moment_camps` 11, `test_ochre_lamps` 8, `test_ochre_haul` 3.
- Asked for, no result yet: what the review added (`test_ochre_last_haul`, `test_ochre_lamps`, `test_ochre_moment_camps`), on this branch and on `team/update-one` without it, where its four new tests must fail.
- Not run: the first five new tests on the version without the first repairs. By reading they fail there.

**UNTESTED**
- Nothing of this was played: no drawn game, no hands on the keys, no exported game.
- An old save with other roads was not loaded; the test uses a small globe that has none of them.
- Looks, sound, controller, other languages.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
