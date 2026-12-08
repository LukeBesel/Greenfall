# The starting scene: look-dev

Where the opening film hands over to play. Lumi has come out of the pod, WREN's voice has cut off, and the game begins:
**a small robot at 4%, an old workbench that has been dead for 300 years, and a town with nothing switched on.**

These are Blender stills (Cycles), not game frames. They are a target for the look of the first minute, built to
`docs/ART_DIRECTION.md` (branch `art/direction`) and the two owner references in `art/concept/`. No game code is changed.

## The frames (`renders/`)

| File | What it is for |
|---|---|
| `start_dusk_play.jpg` | **The hand-over frame.** The play camera behind Lumi as the bars leave: the workbench ahead, the pod behind left, the street running to the sun. |
| `start_dusk_wake.jpg` | **The wake.** Low beside Lumi on the slab: eyes dimmed, one red low-power light, the dead bench beside her. |
| `start_fixed_play.jpg` | The same view after the first job. The bench lamp and screen are the first warm light in the town. |
| `start_dusk_wide.jpg` | The whole yard from above: what stands where. |
| `start_day_play.jpg`, `start_night_play.jpg` | The same yard at mid-morning and at night, to check the look holds at every hour. |
| `board_hours.jpg`, `board_palette.jpg` | The four hours side by side, and the palette against the art-direction values. |

## The look in five rules

1. **One shaft of light.** The low sun stands at the end of one street and reaches the yard through that gap only. The shaft
   falls across the bench and Lumi; everything else is in cool shade. The player's eye goes to the bench without a beam or an arrow.
2. **Nothing is on.** At the wake no lamp, window, screen or sign is lit. The only made light in the frame is Lumi's faint cyan
   and one small signal-red light on her chest (red means low power, art direction section 4). Amber does not appear until
   the bench is fixed; then the bench lamp is the first warm light, and it means "you did that".
3. **Dark, damp ground.** The pad is 3 m concrete slabs with real joints and puddles that mirror the sky. The street is dark
   asphalt, dry between a few puddles. Neither is pale, and neither may read as a sheet of water: there is no lake in this town,
   and the street ends in more town, not in a bright horizon.
4. **Trash you can name, in heaps, with clear ground between.** Monitors, boxes, crates, tyres, bags, a covered car. Beige, grey
   and brown first; every vendor prop is pulled to 55% of its saturation. The slab itself is nearly clear, so the bench stands alone.
5. **Empty and still.** A wide square, long sight lines, a thin line of smoke from the pod, nothing else moving.

## The pieces

- **The workbench** (the Settlers' street furniture, so old-town teal enamel): two drawer pedestals on steel feet, a scarred
  worktop on a steel apron with one service-orange edge band, a back panel with a dead screen, a tool rail and an arm lamp
  that hangs down until the bench is fixed. One drawer left open, a vise, a toolbox, an oil tin, gloves. A cable runs to a
  dead utility box behind. Every part does something; nothing glows.
- **Lumi** is the game's own mesh (`art/models/aurora/aurora.glb`) with look-dev materials: warm off-white shell, graphite,
  orange. At 4% her eye rings and ear rings are turned well down, and her hover ring is off in the wake frame and faint in the play frame.
- **The pod** is a stand-in modelled to the description in `story/escape_pod.gd` (heat shield with a tangerine rim, gumdrop
  body, window row, open door, three legs), sooty, leaning in broken asphalt. It is there for its place and its weight in the
  frame, not as a design for the pod.
- **The town**: 2 to 4 floors of brick and stone round a square, windows set in 20 cm with sills and lintels, pavements with
  kerb stones, dead street lamps, one plain sign that names the place (LANDING YARD 1). Towers only in the haze.

## Light recipe (per look, as set in `build_start_scene.py` `LOOKS`)

| Look | Key | Where the key stands | Fill | Haze | Exposure |
|---|---|---|---|---|---|
| dusk | `#ffb070`, 14 W/m2 | 6.5 degrees up, 9 degrees left of straight behind the scene | sky 0.30, cloud shade `#4f5870` | `#c9a894`, thin | -0.8 EV |
| fixed | as dusk, plus a 420 W warm spot (`#ffc98a`) in the bench lamp and an amber screen | | | | |
| day | `#ffe9c8`, 7 W/m2 | 33 degrees up, behind right | sky 0.13 | `#d6c4b2` | -0.5 EV |
| night | moon `#9fb4d8`, 0.42 W/m2 | 42 degrees up, to the left and a little behind the camera | soft cool fill from lit cloud | `#56688c`, very thin | +2.9 EV |

Tone mapping is AgX. The art direction's numbers for a play frame, measured with `tools/frame_stats.py`:

| Frame | Mean | Ground band | Crushed | Clipped | Saturation | Against the page |
|---|---|---|---|---|---|---|
| `start_dusk_play.jpg` | 83 | 58 | 0.2% | 1.2% | 0.34 | dusk mean 60-95 and ground 40+ met; clipped over 0.5% because the sun's disc and its reflection are in frame |
| `start_dusk_wake.jpg` | 90 | 61 | 4.4% | 0.4% | 0.29 | a film frame, not a play frame: the shade under the bench is crushed and should be lifted if this angle is used in play |
| `start_fixed_play.jpg` | 86 | 63 | 0.2% | 1.2% | 0.35 | as dusk |
| `start_dusk_wide.jpg` | 84 | 54 | 0.0% | 2.3% | 0.44 | the sun is in frame; more orange than a play frame should be |
| `start_day_play.jpg` | 97 | 85 | 0.1% | 0.0% | 0.17 | day mean 85-125 and ground 55-100 met; saturation under the 0.25-0.38 band: this day is too grey |
| `start_night_play.jpg` | 52 | 46 | 2.6% | 0.0% | 0.36 | night mean 40-65 and ground 35+ met; p5 is 7 (wants 10+) and crushed is over 0.5% |

## How it hands over from the film

The film's last shots (`data/intro_shots.json`: `bench`, `alone`, `handoff`) end behind Lumi with the old workbench ahead.
`start_dusk_play.jpg` is that camera at the moment play begins. What the look asks of the hand-over:

- The film's world shots and the first play frame share one hour and one sun. Dusk is the suggestion: it is the art
  direction's "best hour", it matches `world_target.jpg`, and a low sun is what makes the single shaft possible.
- The 4% battery cue in the `look` shot and the red light on Lumi's chest are the same fact, said once each.
- The amber guide beam, ring and arrows that stand on the bench today (`film_bench_end.jpg` in the art review) are not in
  these frames. The shaft of light does that job for the first seconds. If a guide is still needed, one thin amber beam.

## What the game would need to change to reach this (for the tracks that own those files)

1. Start hour and sun direction chosen so the sun stands at the end of one street from the yard.
2. Pad: darker, damp slabs with joints (today: pale, speckled). Street: dark asphalt with a few puddles (today: pale sand).
3. Trash near the yard gathered into heaps with clear ground between (today: an even carpet).
4. Every lamp, window and sign off at the start; the bench's own lamp comes on with the first job.
5. Lumi's glow follows the Bloom Core level: thin and dim at 4%, and one red low-power light.
6. The far end of the start street closed by buildings in haze.

## Known faults in these frames

- **Night: the street is too pale.** Beyond the pad the asphalt reads like frost under the moon. Two tries (thinner haze, a
  drier street) did not cure it and the cause is not found. Use the night frame for the bench, Lumi and the buildings, not for the ground.
- **Day is too grey** (saturation 0.17). The warm key needs to be stronger against the sky. Dusk is the look that was tuned.
- **Dusk, beyond the pad**: the street in the sun's path is pale from glare. It is asphalt, but it is the weakest part of the frame.
- The town is built only where the cameras look. In the wide frame the ground runs empty to the horizon at the left.
- The pod's smoke is a thin dark line; in the game it should be greyer and softer.

## What these frames are not

- Not the game renderer. Cycles traces real reflections and soft shadows; the game on Compatibility will need baked or faked
  versions of the puddle mirror and the shaft. Nothing here says anything about frame rate.
- Lumi's fingers are not shown (the game places them at run time). The pod and the buildings are stand-ins.
- The sign's lettering is Blender's built-in font, a placeholder for the plain condensed capitals the art direction asks for.

## Re-rendering

```
pip install bpy            # the Blender 5.3 Python module; no GPU needed
python3 art/ext/start/build_start_scene.py --look dusk --shot play --out art/ext/start/renders/start_dusk_play.jpg
python3 art/ext/start/make_board.py
```

`--look dusk|day|night|fixed`, `--shot play|wake|wide|pod`, `--res 1600x900`, `--samples 96`, `--seed 7`, `--blend FILE`
(also saves the scene). One 1600x900 frame takes about five minutes on four cores: one minute to build, four to render.
Everything is in the one script: the palette (`P`), the looks (`LOOKS`), the cameras (`SHOTS`), then one function per piece.

## Sources

Lumi: `art/models/aurora/aurora.glb`. Props and surface textures: the Poly Haven sets already in `art/vendor/polyhaven`
(CC0, credited in `docs/CREDITS.md`). The workbench, pod, town, pad and sky are modelled or written in the script.
