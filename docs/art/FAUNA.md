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
