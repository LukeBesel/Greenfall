Requested by Lucas

This work is in `team/update-one` already (PR 440). What is left on this branch is one more check in a test and this text.

> 25 Dec, later: taken into `team/animals-anvil-looks`, where every animal here has a new sculpted body (docs/art/FAUNA.md), the marked lizard is a sculpted model instead of code (`loft()` and `LATE` are gone) and the slag terraces call their own herd of goats (`AnvilFauna.with_tip_herd`).

**Looked through once more after that merge** (read, not run)
- All of Anvil's animals use the new way of building bodies. Each model has its joints, and the skins' pictures are imported like the others'. By their models, the small ones that walk stand on the ground to within 2 mm (the goats were not measured).
- The goats move with the walk and gallop of their old skeleton at the right speeds. They have no action for lying down, so a sleeping goat still sinks into the ground up to its belly, as before.
- New check in `tests/test_fauna_baked.gd`: the ready-made file of each planet names the same skin pictures as the models. Without them an animal would be drawn in the colours of its masks, and no test looked at that.

# Anvil gets animals of its own: goats, jackdaws, kestrels, hares, bats, toads and moths

**What a player gets**
Seven animals come back to Anvil in steps, each with a page in the Codex and a photo for the Collection:

- **Jackdaws** on the first clean ground. Now and then the whole flock goes up and tumbles about. At night they sleep up on the girders.
- **Lantern moths** wherever a lamp is lit beside clean ground, after dark. **Slag toads** by the ponds, day and night.
- **Cinder hares** on new grass, awake in the evening and at night, a pair of **kestrels** that hang in the wind over the warm stacks, and **chimney bats** that pour out of the chimneys at dusk and go back in the morning.
- **Slag goats** with their kids last, once a fifth of the planet is clean. At Slagback Quarry they live up on the slag terraces and jump from bench to bench.

**The lizard** has markings on Anvil: slag-black saddles with a rust-red edge, a ringed tail, a black stripe through the eye, pale flecks and a pale belly. On Ochre it keeps its sand colours.

Nothing on legs walks over lava or hot metal any more. That holds for the pigeons and lizards too.

This is `team/planet-animals-anvil` (PR 383), brought to the newest update in the same way as the animals of the other four planets.

**What changed**
- New: `fauna/planets/anvil_life.gd` (what these animals do), `fauna/models/anvil.gd` (the model list), the models in `art/models/fauna/`, `tests/test_fauna_anvil.gd`, `tools/anvil_fauna_shots.gd` (pictures), `tools/words/new/playtest-anvil-animals.json` (35 texts in six languages).
- `data/planets/anvil/fauna.json`: the seven animals, and the lizard's other model.
- `planet/planets/anvil/anvil_kit.gd`, `anvil_sites.gd`, `anvil_hubs.gd`, `cast_fire_props.gd`: chimneys, lamps, terraces, lava and the casting moulds are only marked for the animals. Nothing looks different.
- `fauna/fauna.gd`, small hooks and nothing else: `PERCH_LIKE` (jackdaw), two calls of `AnvilFauna.add_hot`, a few lines each in `_spawn`, `_update`, `_draw_pass` and `_batch`, `sight_m` in `_sightings`, `body_m` in `_body_size`. `fauna/fauna_space.gd` is the update's.
- `fauna/fauna_rules.gd`: a planet's look may name another model (the lizard's).
- `docs/ASSET_SOURCES.md`: the models are our own work, no outside files.
- Saves need no migration.

**Repaired since PR 383**
- The moths did not show in its pictures. Four reasons were found by reading: the picture tool called a function that does not exist and so never lit the lamps; its hour (0.77) still counts as day; it put Lumi too far from the lamps; after one failed try a moth waited 20 seconds. All four are repaired. The moths are also larger, more of them come, and now and then one swings down through the light.
- Bats and moths that left went by a clock that runs differently in some states. They have one of their own now.
- The lava was measured by its box, so the ground beside a bent channel was closed too. Now every half metre of the lava itself is marked.

**What the review changed**
- The lizard's markings, and more life at night: jackdaws stay to roost, moths come from the first clean ground on (they came one step later).
- The update's own repairs to the animals and this branch fit together now. A kestrel whose post was taken away would have glided down and hung just over the ground. A flock of jackdaws that found no place to land after its tumble would have gone on in wide circles low over the yard.
- The lava was read back from the graphics card after every change of a base, which can stop the picture for up to 30 ms. It is worked out from the lava's own line now.
- Room between sleeping animals (job G6, for Anvil's): goats and hares counted as smaller than they are. A test looks at a herd and at six hares asleep.
- Jackdaws at play run at a jackdaw's pace.

**Where each animal can be seen**
Start flags for all: `--fixed-fps 10 -- --fresh --orbit --orbit-planet=anvil --no-intro --no-hud --no-banner --life-clean=8,5 --life-grown --fauna-lakes --fauna-planet=0.5`

- At the first base, Cinder Gate, in one run: `--anvil-fauna-shots=PREFIX --anvil-fauna-level=3 --anvil-fauna-list="lizard:lizard:0.5:4,jackdaw:jackdaw:0.5:8,tumble:jackdaw:0.5:16:20,kestrel:kestrel:0.5:16,hare:anvil_hare:0.5:6,bats:works_bat:0.85:14:30,moths:lantern_moth:0.85:8:20,roost:jackdaw:0.9:10,toad:slag_toad:0.5:4"`
- At Slagback Quarry: `--anvil-fauna-shots=PREFIX --anvil-fauna-hub=4 --anvil-fauna-level=4 --anvil-fauna-list="goat:anvil_goat:0.5:16:20,asleep:anvil_goat:0.95:12"`
- The run writes `PREFIX_<name>_play.png` (behind Lumi), `_close.png` and a short clip, prints a `[shots]` line for each, and quits.

**How it was tested**
Not run yet: the tests are asked for (test_fauna_anvil, the other animal tests, test_side_content, the tests of Anvil's bases, slag and casting yard), no result so far.

**UNTESTED**
- No picture was made on this branch: every animal, and the lizard's markings, still has to be seen here, with the flags above.
- By hand in the game, and an exported build.
- How the seven look and run on Low.
- The voices named in the data (`fauna_anvil_jackdaw` and four more) have no sound files yet, as on Rime and Ochre. These animals are silent.
- The translations were not read by native speakers.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
