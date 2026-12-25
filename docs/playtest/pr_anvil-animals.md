Requested by Lucas

NOT READY yet: every animal still has to be seen in a picture. Needs a review.

# Anvil gets animals of its own: goats, jackdaws, kestrels, hares, bats, toads and moths

**What a player gets**
Seven animals come back to Anvil in steps, each with a page in the Codex and a photo for the Collection:

- **Jackdaws** on the first clean ground, by day. Now and then the whole flock goes up and tumbles about.
- **Slag toads** by the ponds. **Lantern moths** round the lit lamps of a repaired base, after dark.
- **Cinder hares** on new grass, a pair of **kestrels** that hang in the wind over the warm stacks, and **chimney bats** that pour out of the chimneys at dusk and go back in the morning.
- **Slag goats** with their kids last, once a fifth of the planet is clean. At Slagback Quarry they live up on the slag terraces and jump from bench to bench.

Nothing on legs walks over lava or hot metal any more. That holds for the pigeons and lizards too.

This is `team/planet-animals-anvil` (PR 383), brought to the newest update in the same way as the animals of the other four planets.

**What changed**
- New: `fauna/planets/anvil_life.gd` (what these animals do), `fauna/models/anvil.gd`, the models in `art/models/fauna/`, `tests/test_fauna_anvil.gd`, `tools/anvil_fauna_shots.gd` (pictures), `tools/words/new/playtest-anvil-animals.json` (35 texts in six languages).
- `data/planets/anvil/fauna.json`: the seven animals.
- `planet/planets/anvil/anvil_kit.gd`, `anvil_sites.gd`, `anvil_hubs.gd`, `cast_fire_props.gd`: chimneys, lamps, terraces, lava and the casting moulds are only marked for the animals. Nothing looks different.
- `fauna/fauna.gd`, eight small hooks and nothing else: `PERCH_LIKE` (jackdaw), two calls of `AnvilFauna.add_hot`, a few lines each in `_spawn`, `_update` and `_draw_pass`, `sight_m` in `_sightings`, `body_m` in `_body_size`. `fauna/fauna_space.gd` is the update's.
- Saves need no migration.

**Repaired since PR 383**
- The moths did not show in its pictures. Four reasons were found by reading: the picture tool called a function that does not exist and so never lit the lamps; its hour (0.77) still counts as day; it put Lumi too far from the lamps; after one failed try a moth waited 20 seconds. All four are repaired. The moths are also larger, more of them come, and now and then one swings down through the light.
- Bats and moths that left went by a clock that runs differently in some states. They have one of their own now.
- The lava was measured by its box, so the ground beside a bent channel was closed too. Now every half metre of the lava itself is marked.

**Where each animal can be seen**
Start flags for all: `--fixed-fps 10 -- --fresh --orbit --orbit-planet=anvil --no-intro --no-hud --no-banner --life-clean=8,5 --life-grown --fauna-lakes --fauna-planet=0.5`

- At the first base, Cinder Gate, in one run: `--anvil-fauna-shots=PREFIX --anvil-fauna-level=3 --anvil-fauna-list="jackdaw:jackdaw:0.5:8,tumble:jackdaw:0.5:16:20,kestrel:kestrel:0.5:16,hare:anvil_hare:0.5:6,bats:works_bat:0.85:14:30,moths:lantern_moth:0.85:8:20,toad:slag_toad:0.5:4"`
- At Slagback Quarry: `--anvil-fauna-shots=PREFIX --anvil-fauna-hub=4 --anvil-fauna-level=4 --anvil-fauna-list="goat:anvil_goat:0.5:16:20"`
- The run writes `PREFIX_<name>_play.png` (behind Lumi), `_close.png` and a short clip, prints a `[shots]` line for each, and quits.

**How it was tested**
TESTS_HERE

**UNTESTED**
- No picture was made: every animal still has to be seen, with the flags above. The picture tool itself has not been run since its repair.
- By hand in the game, and an exported build.
- How the seven look and run on Low.
- The voices named in the data (`fauna_anvil_jackdaw` and four more) have no sound files yet, as on Rime and Ochre. These animals are silent.
- The translations were not read by native speakers.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
