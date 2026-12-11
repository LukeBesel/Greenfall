# harbour: key art for the ground half of "Landfall"

Rendered from `source/harbour/harbour_scene.py` (Blender 5.3, Cycles) and finished by `harbour_post.py`.
Lumi is the in-game `art/models/aurora/aurora.glb` with the lumi helper's lookdev materials; junk is
`art/models/junk/junk_kit.glb` and Poly Haven CC0 props; the sky, town, quay, cranes and pod are built in the script.

| File | Shot | Notes |
|---|---|---|
| `key_first_steps.jpg` (1920x1080) | S9 FIRST STEPS | Low and close (camera 0.6 m up, 28 mm): Lumi holds a crushed red can on a thin cyan beam; in front of it the clean patch, a crisp rectangle of dark wet asphalt that mirrors Lumi's glow and the sky. The sun sits behind the cranes, the sea is on the left, the town on the right. Preset `first_steps`, 96 samples. |
| `key_first_look.jpg` (1920x1080) | S8 FIRST LOOK, top of the crane | Over Lumi from 4.4 m up and 11 m back (24 mm): the quay with its heaps, the sea and pilings on the left, the town in haze. No clean patch yet. Preset `first_look`, 40 samples. |

Differences from the storyboard, on purpose: S9's camera is 0.6 m up, not 0.35 m, and 28 mm, not 35 mm, so that the patch
shows Lumi's reflection; S8's top position is lower and further back (4.4 m / 11 m, not 6 m / 7 m), which is what puts Lumi
in the lower third with the horizon in the upper third at 24 mm.

Only Lumi is cyan. No purple, bunting, rings or sparkles. No 3840 version was made (one 1080p frame took 24 minutes on one core).


---

# Opening: crash town and harbour concept renders

Concept frames for the ground shots of the opening film: the trash-buried street where the pod comes
down, and the Garden Row harbour (base 2, on the ocean). They are paintings to aim at, not game
assets: nothing here is loaded by the game, and nothing in the game was changed.

Everything is built by the scripts in `scripts/` with Blender's Python module and rendered with
Cycles on the CPU. All surfaces are procedural. No image textures, no downloaded models, no
generated pictures.

## The frames (1600x900, dusk, sun under 12 degrees and behind the scene)

| File | What it shows | Film shots it is for (`data/intro_shots.json`) |
|---|---|---|
| `crash_town_wide.jpg` | The street from a first-floor height: the furrow, the pod in its berm, Lumi at the door, heaps against the house fronts, the street running to the sun | `impact`, `dust` |
| `crash_town_low.jpg` | Low over the wet ground to the open door: cabin light, Lumi's cyan, a puddle holding the sky | `hatch` |
| `crash_town_door.jpg` | From behind the pod: what Lumi sees. The pod's long shadow, the furrow, a town of trash | `look`, `alone` |
| `harbour_quay.jpg` | Garden Row from the quay: slabs, teal railing, the old pier's pilings, the terrace with its walled front beds, the plain sign | later travel to base 2; a still for the storyboard |
| `harbour_high.jpg` | The same site from over the water: quay wall, slipway, pier, the whole row | establishing shot |
| `harbour_slip.jpg` | The slipway at water level: a skiff, open ocean, the breakwater and its dark lighthouse | a quiet beat; shows the town is on the sea, not a lake |
| `material_board.jpg` | The twelve surfaces both scenes use, in mid-morning light | texture reference |
| `contact_sheet.jpg` | All of the above on one page | |

## How they follow docs/ART_DIRECTION.md

- The one-line look: a quiet, wet, worn harbour town at low sun, a small clean robot.
- Palette section 2 by value: asphalt, slab `#8c7671`, brick `#6b4a40`, cardboard and old plastic for
  the trash, water `#3c4658`, shell white `#d9d2c4`, graphite, one service-orange band on the pod,
  teal enamel only on the old town's railings, lamp posts and sign.
- Accents: cyan is on Lumi alone. No beams, rings, violet, bunting, murals or lit signs. The town has
  been dead for three hundred years, so no window or street lamp is on: the only lights are the
  pod's cabin and Lumi.
- Trash is things you can name (monitor, tower, keyboard, carton, crate, bottle, can, drum, tyre,
  bag, plank, fridge, washer) in heaps against the walls with clear ground between.
- Town: 2 to 5 floors of 3.2 m, windows set in 22 cm with sills and lintels, 21 cm bricks, towers
  only in the far haze. The start town has no water in it. Garden Row faces open ocean.
- The pod follows `story/escape_pod.gd`: dark heat shield with an orange rim, squat twelve-sided
  body, flat shoulder with a collar and cap, window row over the door, three legs with round pads.

## What these are not

- Lumi is a small stand-in for scale (round helmet, black visor, two cyan eyes). Her model sheet is
  `art/concept/lumi_concept.png`, not this.
- The pod is a concept build, not the game's mesh.
- Colours were judged on these renders only. Nothing here says anything about how the game looks on
  a real GPU.

## Render them again

```
pip install --break-system-packages bpy        # Blender 5.3 as a Python module
cd art/ext/opening/harbour/scripts
python3 crash_town.py ..  [--shots wide,low,door] [--res 1600x900] [--samples 128]
python3 harbour.py ..     [--shots quay,high,slip]
python3 material_board.py ..
python3 contact_sheet.py ..
```

A quick look takes about 20 seconds a frame with `--res 800x450 --samples 24`. A full frame takes a
few minutes on 4 cores. The scenes are seeded, so a re-render gives the same picture.

| Script | Holds |
|---|---|
| `gf_kit.py` | scene set-up, the dusk sky, every material, the mesh builder, trash props, buildings, the pod, the Lumi stand-in, lamp post, sign |
| `crash_town.py` | the street: heaps, furrow and berm, two rows of blocks, cameras `wide`, `low`, `door` |
| `harbour.py` | Garden Row: quay, railing, pier, slipway and skiff, terrace and front beds, breakwater, cameras `quay`, `high`, `slip` |
| `material_board.py` | the twelve swatches |
| `contact_sheet.py` | joins the frames into one sheet |

To move a camera, edit the `CAMS` table at the top of the scene script. To change the hour, edit
`SUN_EL` and `SUN_AZ` (degrees up, and round from +X toward +Y).
