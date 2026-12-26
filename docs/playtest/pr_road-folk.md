Requested by Lucas

# Two old things on each later planet want a lift (B19)

State: merged into `team/update-one` already; this is the review on top of it. Reviewed by a second helper, who read the whole diff. The tests of the review are asked for and have no result yet, and the review has not seen it in the drawn game.

**What is new**
Verdance has a garden gnome who wants a lift. Each later planet has two now. They are found objects, not people: no names, no faces, no voices. Each stands on a crate near one base with a cardboard sign that names the base it longs for. Lumi and Juno do the talking. E takes it along in Lumi's chest, and it gets off by itself in the yard of its base.

| Planet | What | From | To |
|---|---|---|---|
| Ochre | a toy sailing boat | Old Haul Depot | Spring Terraces |
| Ochre | a weathervane out of the wind | The Fallen Wheel | Bench Cut |
| Tidewell | an anchor without a ship | Saltpan Landing | The Ore Barge |
| Tidewell | an old brass diving helmet | North Quay | Pim's Hill |
| Rime | a beach ball, flat from the cold | Drill Camp | Thaw Springs |
| Rime | a worn-out snow shovel | Lantern Lake | Glasshouse Ridge |
| Anvil | a workshop figure of nuts and bolts with a flag | Cinder Gate | Tipple Junction |
| Anvil | a fishing rod in a bucket | Furnace Row | Stillwater Towers |

- Like the gnome they pay nothing, stand in no list, and nobody asks for them.
- The place is looked for once, when Lumi first comes near the base: dry ground he can walk to, off the lane, on a road's hex where there is one. It is kept in the save.
- While one rides along it is only a number in the save (`GameState.flags.road_lifts`), so water and lava cannot take it.

**What the review changed**
- None of them waits on a race course any more. Lantern Lake on Rime, where the snow shovel waits, has two courses round it, and nothing kept the solid crate off them. A place an older save kept on a course is looked for again.
- `tests/test_road_lifts_ground.gd` (new) looks for all eight places on the real ground of all four planets: survey, bases, roads, buildings between the bases, race courses. It prints where each one waits.
- `test_road_lifts` has a case for a race course.
- Five of the six `.uid` files had numbers too large for Godot; all six have new ones by the team's rule.

**What changed** (files)
- Not of this job, changed as little as possible: `scenes/slice_orbit.gd` (two lines: the later planets call the new script), `planet/sites/road_folk.gd` (the gnome's hop into the chest is a function of its own now), `planet/sites/road_folk_props.gd` (his cardboard sign too, and a helper for round bars).
- New: `planet/sites/road_folk_lifts.gd`, `data/planets/{ochre,tidewell,rime,anvil}/road_folk.json`, `planet/planets/{ochre,tidewell,rime,anvil}/road_folk_props.gd`, `tests/test_road_lifts.gd`.
- `tools/words/new/playtest-road-folk.json`: 48 texts in six languages. `locale/` is not touched.
- `docs/ADJUSTING.md`, `docs/TOOLS.md`.

**How it was tested**
- The newest `team/update-one` (bbb6f229f) is merged in, without a conflict.
- Run on 6f32fbec2, before the lead's repairs: 39 tests, 5 failed. `test_fun_walk` (Verdance's gnome) 13 of 13 and `test_l10n` 11 of 11 passed. `test_planet_files`: 4 of 9 failed, `road_folk.json` was not in the known list; the lead has added it. `test_road_lifts`: 1 of 6 failed, Ochre's boat found no road, because the roads there begin 146 m from the first base; the lead has moved it out to 170 m.
- Asked for again on the newest state, no result yet: these four and `test_road_lifts_ground`.
- `test_road_lifts` takes each of the eight along and home by script on a small test globe, with a save and a load on the way and at the end, and checks the lake case, the pay and the texts.

**UNTESTED**
- The review's changes and its new tests have not run yet.
- The anchor, the diving helmet and the fishing rod stand on open ground: near their bases there is no road within reach.
- That none stands under a base's own drift or dune, or in one of its houses: the check needs the real bases, so no test covers it.
- How the eight look, and whether the longest base names can still be read on the sign (the letters shrink to fit).
- The translations were not read by a native speaker, and `tools/words/check.py` was not run (no Python on this laptop).
- Until the words are merged, the texts show in English in the other languages.

**How to look at one**
`-- --fresh --orbit --no-intro --orbit-planet=rime --road-folk=ball` stands Lumi 9 m before it. With `--road-folk-home` as well it rides along already and he stands on the pad of its base. Names: `boat`, `vane`, `anchor`, `helmet`, `ball`, `shovel`, `bolts`, `rod`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
