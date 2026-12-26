# Lumi for the opening film (Blender, Cycles)

Lumi as she is in the game, shaded and lit for film frames. Target: `art/concept/lumi_concept.png`
("Aurora") and `docs/ART_DIRECTION.md`.

The shapes are not a second model. `build_lumi.py` imports the game's own hero mesh
(`art/models/aurora/aurora.glb`, written by `art/models/aurora/build_aurora.py`) and puts the parts
together the way `player/patch_model.gd` does, so the Lumi in a film shot is the Lumi you play.
When the game mesh changes, run the script again and the film model follows.

## Files
| File | What |
|---|---|
| `build_lumi.py` | assembles, shades, lights and renders; one file, no other inputs than the game's glb and mask atlas |
| `lumi_film.blend` | the turnaround scene, saved by the script (about 10 MB, textures packed). Open it to pose or light a shot by hand |
| `renders/turnaround.jpg` | the concept's five views in a row: front, 3/4, side, back 3/4, back |
| `renders/turnaround_8.jpg` | all eight views |
| `renders/turn_*.png` | the eight frames, 900 x 1100 |
| `renders/hero_studio.png` | the concept's portrait angle, her left arm reaching, 1600 x 1200 |
| `renders/alpha_*.png` | cut-outs with alpha in dusk light (warm low key behind, cool sky fill), 1200 x 1200, for laying over a plate |

## Run
```
pip install bpy pillow            # Blender 5.x as a Python module; headless, CPU
python3 art/ext/opening/lumi/build_lumi.py                       # everything, 160 samples
python3 art/ext/opening/lumi/build_lumi.py --views turn --only front,side --samples 48 --scale 60   # a quick look
python3 art/ext/opening/lumi/build_lumi.py --views turn --blend art/ext/opening/lumi/lumi_film.blend
```
`--views` is `turn`, `hero`, `alpha` or `all`. On 4 CPU cores a turnaround frame takes about a minute at 160 samples.
Do not name a script next to it `inspect.py` or after any other standard module: `import bpy` then fails at start.

## What was matched to the concept
- **Shell**: Settler white `#d9d2c4` with a clear coat; small dark chips down to primer, denser on bevels (the game's baked
  edge mask); a little rust in and around the chips; grime in the seams (the baked occlusion mask). No tiling noise.
- **Graphite, steel, rubber**: joints, claws, ear modules, cables. The one orange is the service orange `#d9772b`.
- **Visor and eyes**: black glass that shows the light; two cyan discs with a dark pupil set a little up and to one side
  and a small glint, as on the concept's portrait. Eye size and spacing are the game's (`bot_face.gdshader` values).
- **Lit things** are few and thin: eyes, ear rings, chest seam, hover ring (cyan, Lumi's colour); cheek and vent lamps
  (amber); two latches (orange). They are bright enough to read and no brighter.
- **Poses** use the game's own arm angles: `rest` (the idle), `sheet` (turnaround), `reach` (the portrait).

## Where it departs from the game mesh, on purpose
- `HEAD_SQUASH = 0.90`: the head group is pressed 10% in height. The concept's helmet is a wider, lower pill than the
  game's (0.70 wide, 0.66 tall). Eyes and ear discs are corrected so they stay round. Set it to 1.0 for the game's exact head.
- The eyes are the concept's filled crescent. The game draws a thinner C ring.
- The ears' lens fins are a dull gunmetal: polished, the dish mirrored the amber cheek lamp as a red dot.

## Not done
- No rig or animation: poses are set by the angles in `POSES`. A spin or a short move is a loop over
  `rig["root"].rotation_euler` and `render()`.
- No scoop beam, no can, no ground set: this is Lumi alone.
- Judged on CPU Cycles stills only. Nobody has checked these against the game on a real GPU.
