# Animals (track A6, art/fauna)

How to look: `tools/fauna_tour.sh OUTDIR` (every animal from the play camera, noon and dusk, a still, a close
view and a burst of frames, one globe load), `tools/fauna_lineup.tscn` (one model, the game's shader, no globe),
`tools/fauna_sheet.py` (contact sheets). Boards: `docs/art/fauna_before.jpg` and `fauna_before_play.jpg` (8 Dec, before), `docs/art/fauna_stage1.jpg` (lineup,
the game's shader) and `fauna_stage1_play.jpg` (play camera and close views in the cleaned start town).
All renders here are software GL, Low, 960x540: nothing below is evidence about a real GPU.

## What the first look found (8 Dec, before any change)
Worst first.
1. **Every shader-rigged animal drew black** on the Compatibility renderer (birds, ducks, rabbits, frogs, fish, the
   far deer and foxes): Godot 4.7 hands a MultiMesh with custom data and no instance colours `COLOR = 0`. The same
   quirk may be behind other black MultiMeshes (the ivy cards): `plants/meadow.gd` has custom data and no colours.
2. **The cat was a plush toy**: a head 16 cm wide on a 37 cm body, eyes a quarter of the face with painted white
   glints, paddle ears with pink insides, signal-orange stripes, eight fur shells of hashed strands that crawl as
   noise, and a sleeping pose that folded into a lump with a spike.
3. **Deer and foxes were low-poly vendor toys** in saturated orange with ball joints and stick legs; walking was
   two leg swings, feet sliding at any speed the game moved them.
4. **Fish** were black and white torpedoes the size of the duck, at the surface.
5. **Frog** signal green with eyes like headlamps; **rabbit** orange with upright pink paddle ears; **robin** with a
   signal-orange breast; every small animal's eye had a painted catchlight.
6. At the play camera a cat is 15 pixels tall: what reads is silhouette, value and how it moves, not detail. The
   saturated coats were the brightest things on screen.
7. Not seen in the first tour: deer, heron, rat (none spawned in the cleaned patch); night.

## Stage 1 (done)
- Instance colours on every fauna batch (`Fauna._batch`), test `tests/test_fauna_rig.gd`.
- Cat, roe deer (doe and buck) and red fox rebuilt in Blender from measured proportions
  (`art/models/fauna/build_quad.py`): one seamless skin of 7-8 thousand triangles, natural coats, small dark eyes,
  no shells, no painted glints. Six cat coats kept (masks), all in house-cat colours.
- Gaits keyed on the feet: each action is foot, hip and chest positions over time, the legs follow by IK, and the
  game plays a gait at ground speed / the speed it was keyed for (`gaits.json`, `FaunaRig.gait_speed`). Walk is a
  four-beat lateral walk (hind, then the fore on that side), the fox trots, deer and fox bound. The body sinks as
  a foot takes the weight. Idles are five seconds long: breathing, one shift of weight, one look, one ear flick.
- Rabbit, fish, robin and frog recoloured to what the animal is; painted catchlights removed.

## Stage 1b (after the art direction, docs/ART_DIRECTION.md)
Boards for review, play camera and close, noon and night, one run of `tools/fauna_tour.sh` with
`TIMES=0.5,0.0 CLEAN=7,5`: `docs/art/fauna/day_play.jpg`, `day_close.jpg`, `night_play.jpg`, `night_close.jpg`.
- Coats one more step down (bible 2: muted naturals, nothing over S 0.6): ginger and calico cats, the fox and
  deer bake, robin breast, pigeon breast and neck, mallard chest and wing patch, rabbit (buff, was chocolate),
  frog (olive, was lime: green is for plants).
- Fish are 0.62 of their size and swim 7 cm deeper: no fin stands out of the water.
- The cat sleeps with its head turned to its paws.
- A walking animal stops in front of a thin prop (a frog hopped through a lamp post: the ends and the middle of
  its path were free, the line was not). Test in `tests/test_fauna_space.gd`.
- The tour's close camera now sees birds (they are not drawn within 3 m of a camera: it stands back and zooms).
- Seen and still wrong: by day the fish read as pale ovals under the surface; the sleeping cat is still long and
  flat from the play camera; a rabbit sat half inside a stack of paving slabs at night (the grid said "IN A
  PROP": it was standing there, not walking); bees are 6 cm striped pills; at play distance by night no animal
  reads at all except by movement (calm, but the player will not know a cat is there). No deer, heron or rat
  spawned in these runs.

## On integration batch 5 (9 Dec)
`docs/art/fauna/batch5_close.jpg` and `batch5_play.jpg`: cat (free, sit, sleep, walk), fox, deer, heron, rat, rabbit at
noon and dusk. Deer, heron and rat do not come to a 7-hex clean patch by themselves: the tour now asks the spawner
for one (`FaunaTour._conjure`), which then leaves, so the heron is caught taking off at ground level (not a judgement
of the heron). Seen: the roe deer and fox read as animals close and at play distance; the cat sleeps curled.
- The art guard's "animations gone" on deer, stag and fox is meant: the vendor clips (Attack, Death, Gallop_Jump,
  Idle_2, Idle_Headlow, HitReact, Jump_toIdle) went with the vendor models; nothing under fauna/, data/ or
  game/wildlife names them. The game plays Idle, Walk, Gallop, Eating (and Sit for the fox).
- The cat's Mouth, Nose and Whisker materials are gone on purpose: nose and mouth are painted in the skin's vertex
  colours, whisker cards are dropped (invisible at 15 px, hair-thin noise close). `FaunaRig._material` no longer
  names them; `tests/test_fauna_rig.gd` fails on a surface whose material FaunaRig does not paint.

## After review 3 (9 Dec)
- The "heron splat" was the tour, not the heron: an animal the tour put down was sent away by the planner at once and
  frozen on the first frame of its take-off (flight mesh at ground level). The tour now keeps it standing; the heron
  stands in `batch5_close.jpg`. Still true and open: the first frames of any bird's take-off use the flight mesh flat
  at ground level (no rearing up, no legs), and the heron's take-off was not caught in a burst.
- Rabbit rebuilt as a crouched wild rabbit (long low loaf, head forward, ears back, darker back, no white muzzle puffs).
- `art/shaders/fauna.gdshader` `coat_sat` 0.55: the shader's 2.2 curve doubled every small animal's saturation; the
  game's look (saturation 1.2) adds to it. Fox and deer bake one more step down.
- Seen in the last run: a walking pigeon sunk to its belly on painted hatch markings (not looked into).

## After the integrator's look at batch 5 (9 Dec, second pass)
- Cat: eyes a quarter larger with a dark rim and a line from the outer corner, a larger nose, a mouth line, brighter
  irises (the one accent), tabby bars with real contrast, the cream coat striped (it was a white cut-out).
- Rabbit: lighter buff, pale lower flank, a white scut, longer ears. Frog: pale throat and belly band, legs that
  stand apart from the body, matt. Pigeon: 0.82 of its size and upright (it read as a duck).
- Boards: `docs/art/fauna/batch5_close.jpg`, `batch5_play.jpg` (noon and dusk).

## Open after stage 1 (seen in the last tour, not fixed yet)
1. Fish: still read as dark torpedoes as long as the duck, drawn at the surface. Wants a smaller fish, under the
   surface, seen as a shadow and a flank, never from the side out of the water.
2. The sleeping cat lies flatter and longer in play than in the lineup (looks stretched): check the blend into
   Sleep and the pose from the play camera.
3. Robin breast still the most saturated thing in a frame; frog eyes still large; ducks' speculum is pure blue.
4. Birds' wings in flight are two paddles; perched and flying birds were not judged this stage (they left the
   close camera). Heron, rat and bees not seen. Night not rendered.
5. The ginger cat on sunlit asphalt is still bright; coats may want one more step down once the art direction
   palette (track A0) exists.
6. Deer did not spawn in the last run (they need the edge of a level 4+ area): seen in the run before it and in
   the lineup only. Arrival as land gets clean (who comes first, how the player notices) is not reworked yet.
7. `tools/fauna_tour.sh`'s close camera loses small animals that move; a rabbit stood "IN A PROP" once in the
   first run (the prop grid said so; not reproduced).

## For track G6 (sound), what each animal needs
- Cat: nothing while it walks or sits. One soft mew when petted (exists). No purr.
- Deer: nothing standing; a short dry rustle of grass when it bounds off (2 takes), far and quiet.
- Fox: nothing.
- Rabbit: nothing; optionally one soft thump when it bolts.
- Birds, ducks, frogs: as now (the rare-call rules of items 86 and 90 stay).

## Verdance's animals (23 Dec)
- Night: pigeons, sparrows and robins sleep on lamp posts, roof edges and boughs (`life.roost`), silent; tawny owls
  (`life.perch: only`) glide from tree to tree; hedgehogs forage and roll up. Models: `build_verdance.py`.
- Families: `life.young` in data/fauna.json (chance, n, size, and a model of its own if it has one) gives any
  species young that keep to a grown one: fawns, cubs, leverets, a hen's string of ducklings.
- Deer and foxes lie down (`Rest`, `Sleep` in build_quad.py); a rabbit's loaf is flatter; fish slimmer; bees brown.
- `FaunaShore`: the waterline, not the cell border, is where animals stop, drink and float. Swimmers hung 0.33 m
  over the globe's water before (that was the fish "drawn at the surface"); fish are now a flank under it.
- `FaunaSpace` measures heights from the ground there, so lamps, trees and props count out of town too, and a
  perch inside a lantern is dropped. In a tree birds sit on boughs too thick to swing (`boughs`).
- The tour takes `species:asleep|drink|play|young|glide|tuck` and `view:0..5`; it waits without drawing.
- Open: at night the play camera shows little of any animal further than about 8 m; a bird's first take-off
  frames are still flat at the ground.

## Sculpted (25 Dec)
Every animal but the glasswing, driftbell, longback, rat and firefly was rebuilt: one seamless body, legs that bend
through soft weights, painted fur, feathers, scales or shell with a normal map.
- Source: `art/models/fauna/sculpt/`. Shapes are distance fields (`sculpt.py`), one file per kind of animal
  (`canids.py`, `cervids.py`, `birds_*.py` ...). `python3 art/models/fauna/sculpt/build.py <id>...` writes
  `<id>_skin.glb`, `<id>_skin_col.png`, `<id>_skin_nrm.png`. Then `--import`, then `tools/bake_fauna.gd`.
- The skin pictures need `process/fix_alpha_border=false` in their `.import`: alpha is a mask in them, and Godot
  otherwise repaints the colour wherever it is 0. Painted colours come out about 1.5 times brighter in the game.
- Small animals go through `fauna.gdshader` (`FaunaModels.skinned` puts pivots and weights in CUSTOM0 and CUSTOM1);
  fox, fennec, deer family and cat keep their skeleton and actions (`build_quad.py`, `build_cat.py`,
  `build_reindeer.py`) and wear the new body with `fauna_fur.gdshader`, which also blinks and shuts their eyes.
- The cat's six coats are one mask picture: red light hair, green stripes, blue how soon a place turns white.
- Anywhere else an animal is drawn: `FaunaModels.dress(material, mesh)`, or `FaunaModels.still(mesh)` if it stands still.
- Anvil's small animals: `sculpt/anvil.py` (`sheet()` makes thin wings: bat, moth). Goat and kid: `cervids.py`, on the
  bones of `build_anvil_goat.py`. The lizard in rust and slag: `reptiles.py`, id `lizard_marked`.
- `skin_lift` (`FaunaRig.lift(k)`): a night scene brightens its animals (the fox and seal in Rime's ending).
