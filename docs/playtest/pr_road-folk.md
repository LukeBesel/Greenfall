Requested by Lucas

# Two old things on each later planet want a lift (B19)

State: not ready yet. The tests are asked for and have no result, and nobody has seen it in the drawn game. It needs a review.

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

**What changed** (files)
- Not of this job, changed as little as possible: `scenes/slice_orbit.gd` (two lines: the later planets call the new script), `planet/sites/road_folk.gd` (the gnome's hop into the chest is a function of its own now), `planet/sites/road_folk_props.gd` (his cardboard sign too, and a helper for round bars).
- New: `planet/sites/road_folk_lifts.gd`, `data/planets/{ochre,tidewell,rime,anvil}/road_folk.json`, `planet/planets/{ochre,tidewell,rime,anvil}/road_folk_props.gd`, `tests/test_road_lifts.gd`.
- `tools/words/new/playtest-road-folk.json`: 48 texts in six languages. `locale/` is not touched.
- `docs/ADJUSTING.md`, `docs/TOOLS.md`.

**How it was tested**
- The newest `team/update-one` (bbb6f229f) is merged in, without a conflict.
- Asked for, no result yet: `test_road_lifts` (new), `test_fun_walk` (Verdance's gnome), `test_planet_files`, `test_l10n`.
- `test_road_lifts` takes each of the eight along and home by script on a small test globe, with a save and a load on the way and at the end, and checks the lake case, the pay and the texts.

**UNTESTED**
- Nothing of this has run yet, neither the tests nor the game.
- Only Ochre's test uses that planet's real roads. Where the others stand on the real Tidewell, Rime and Anvil has to be looked at.
- That none stands under a base's own drift or dune: the check needs the real bases, so no test covers it.
- How the eight look, and whether the longest base names can still be read on the sign (the letters shrink to fit).
- The translations were not read by a native speaker, and `tools/words/check.py` was not run (no Python on this laptop).
- Until the words are merged, the texts show in English in the other languages.

**How to look at one**
`-- --fresh --orbit --no-intro --orbit-planet=rime --road-folk=ball` stands Lumi 9 m before it. With `--road-folk-home` as well it rides along already and he stands on the pad of its base. Names: `boat`, `vane`, `anchor`, `helmet`, `ball`, `shovel`, `bolts`, `rod`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
