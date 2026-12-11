# The starting scene, round 2 (9 Dec 2026)

Round 1 (`README.md`) set the yard up from the game's layout. Round 2 fixes what the owner and the lead saw wrong in it, puts
the real film Lumi and the shared pod in, moves the camera to the game's own play camera, and hands the film over to it as
a rendered, moving shot (S10, `art/ext/opening/film/s10_handoff.mp4`).

Blender stills (Cycles, CPU), not game frames. No game code is changed.

## The frames (`renders/v2/`)

| File | What it is | Verdict |
|---|---|---|
| `play_dusk.jpg` | The hand-off frame: the game's follow camera behind Lumi at dusk. 1920x1080. | The best of the set. One warm shaft across the slab, cool shade, puddles that mirror the sky, heaps you can name. |
| `play_dusk_guide.jpg` | The same frame with the one amber guide lit at the bench. | Good. Thin soft column, no ring. Used as the last frame of S10. |
| `play_day.jpg` | The same camera at mid-morning. 1920x1080. | The light is right (warm key, blue fill, readable shadows). The street asphalt is too dark and the cloud is streaky. |
| `play_night.jpg` | The same camera at night. 1920x1080. | No more snow. Blue town, warm pod, one lit window, lamps. The slab is muddy and the lamp pools are faint. |
| `wide_dusk.jpg` | The whole yard from above at dusk. 1600x900. | Fair. It shows the layout (pad, bench, pod, heaps with bare ground between) and the warm shaft down the street. The pod's smoke is a hard dark stripe up the building behind it, the far towers are flat orange cards, and the sky at the top right is burnt out: 2.0% of the frame is clipped, over the 0.5% rule (mean 82.9, crushed 0.00%). 16 samples. |
| `board_hours_v2.jpg` | Day, dusk and night side by side (1280x720 each), captioned in Inter. `make_board_v2.py`. | Done. It shows the three hours fairly, faults included: day's dark asphalt, night's faint lamp pools. |

Measured with `tools/frame_stats.py` (art direction: crushed and clipped under 0.5%):

| Frame | Mean | p5 | p95 | Crushed | Clipped | Saturation | Ground band |
|---|---|---|---|---|---|---|---|
| `play_day.jpg` | 75.4 | 31.8 | 157.9 | 0.06% | 0.00% | 0.27 | 64.5 |
| `play_dusk.jpg` | 66.6 | 16.1 | 225.6 | 0.15% | 0.25% | 0.34 | 37.8 |
| `play_night.jpg` | 44.3 | 20.6 | 75.1 | 0.16% | 0.00% | 0.41 | 42.2 |

Day's mean (75) is under the art direction's day band (85 to 125). Dusk's ground band (38) is just under its 40.

## What was wrong in round 1 and what was done

1. **Lumi was a stand-in.** She is now the film model: `build_start_scene.py` imports `art/ext/opening/lumi/build_lumi.py`
   and calls its `assemble()` and `materials()` (that file is not edited). Its `assemble()` starts from an empty file, so
   it runs first and the yard is built round her. Her glow is set per look (`lumi_glow`) so the cyan stays a small accent.
2. **The night ground read as snow.** The cause was not the roughness of the asphalt. Round 1's haze was a volume box
   whose floor lay exactly in the plane of the street, and Cycles lit the street as if it stood inside thick fog. The pad,
   12 cm higher, was spared, which is why only the street went pale. The same fault was the "glare" on the dusk street.
   The volume is gone (see "Haze"). A second fault sat under it: the ground and wall meshes have no UVs, so their
   tangent-space normal maps had no tangent. Floors now read the map in world space and walls take a bump from the photo.
3. **Day was flat and grey, dusk one orange.** Every look is now a warm key against a cooler sky fill (`sky_tint` cools
   the sky dome). In the day look the sun stands behind the camera's left shoulder, so the fronts across the square are lit
   warm against a blue sky and every object throws a shadow you can read.
4. **A flat plaza with confetti.** Trash is in themed heaps (the screens and stoves, the boxes, the tyres, the bags), packed
   close with a second layer on top, and the ground between is bare. Two heaps stand on the slab left and right of the lane
   from Lumi to the bench. Added: gully grates at the kerbs, old stains in the ground material, more weeds in the slab
   joints, three states of wet (dry and matt, damp and dark, standing water as a mirror).
   A slab's flat top was shaded smooth with its bevel and took a false dark band at a low sun: flat faces are now flat.
5. **Buildings were boxes.** Windows were already set in with sills and lintels. Added: ivy climbing from the ground
   (olive, part of it dead), downpipes, more blocks closing the left and right of the square (the game camera is wide),
   and very few lit windows at dusk and night (3% of upper windows; the town is dead).
6. **The pod** is the shared one, `art/ext/opening/source/shared/pod.py` `build_pod(hatch_open=1.0)`, standing a little
   off level with its door toward the yard and its cabin lamp on.

## The play camera

`planet/sphere/sphere_cam.gd`: fov 70 (vertical), 6.2 m from a focus 1.1 m above Lumi's feet, pitch -0.32 rad, straight
behind her. In the script: `game_cam_pose()`. Lumi stands at (-0.35, -1.5) on the pad, heading 7 degrees right of the yard's
long axis, the bench ahead right, the pod ahead left. This camera is high and wide: Lumi is small and two thirds of the
frame is ground, so the ground has to carry the picture.

## Light rig per hour

Angles are given against the play camera at the hand-off: azimuth 0 is straight ahead of the camera, negative is to its
left. `rotation_degrees` assumes the camera looks down -Z, so turn it by the camera's own yaw on the globe.
The Blender columns are what made the frames. **The Godot columns are starting values worked out from them, not checked
in the engine**: on the Compatibility renderer the light track will have to tune energy and ambient by eye against the
"what to match" colours below.

### Blender (as rendered)

| | Day | Dusk | Night |
|---|---|---|---|
| Key colour | `#ffe6c0` | `#ffb070` | `#86a8ee` (moon) |
| Key strength (W/m2) | 5.2 | 11.0 | 0.24 |
| Key elevation | 34 | 6.5 | 38 |
| Key azimuth (camera) | -135 (behind left) | -16 (ahead left, down the street) | -135 |
| Sun disc angle | 1.2 | 1.2 | 1.0 |
| Sky | Nishita sky x 0.085, tint (0.85, 0.97, 1.22), 50% broken cloud | Nishita sky x 0.50, tint (0.80, 0.95, 1.30), 52% cloud | gradient `#1b2944` horizon to `#070b16` zenith, x 0.5 |
| Haze (in the shaders) | `#aebdd2` away from the sun, `#e6e2da` toward it; 0.0018 per m | `#727080` away, `#ffb88a` toward; 0.0020 per m | `#1c2b4a`; 0.0019 per m |
| Exposure (EV), view | -0.35, AgX Medium High Contrast | -0.35, AgX Medium High Contrast | +3.3, AgX Base Contrast |
| Lamps | none | none (pod cabin lamp only) | 3 street lamps `#ffc98a` at 3.3 m (95 W, 70 W, 130 W), bench lamp 12 W spot |
| Lit windows | none | 3% of upper windows, `#ffc98a` | 3% |
| Lumi glow factor | 2.2 | 1.6 | 0.085 |

### Godot (starting values)

| | Day | Dusk | Night |
|---|---|---|---|
| DirectionalLight3D color | `#ffe6c0` | `#ffb070` | `#86a8ee` |
| DirectionalLight3D energy | 1.3 | 1.8 | 0.35 |
| rotation_degrees (x, y) | (-34, 315) | (-6.5, 196) | (-38, 315) |
| light_angular_distance | 1.2 | 1.2 | 1.0 |
| Shadows | on, soft | on, long; blur 1.5 | on, soft |
| Sky top / horizon | `#7b9ec8` / `#b9c6d6` | `#7f8ea6` / `#f1d9c0` (brightest toward the sun) | `#101a30` / `#1b2944` |
| Ambient color, energy | `#8fa6c8`, 0.55 | `#4a5a78`, 0.60 | `#1f2f52`, 0.45 |
| Fog color, density | `#aebdd2`, 0.0018 | `#8a8088`, 0.0020 | `#1c2b4a`, 0.0019 |
| Fog sun scatter, sun color | 0.15 | 0.45, `#ffb88a` | 0 |
| Tonemap, exposure | AgX (or Filmic), 1.0 | AgX, 1.0 | AgX, 1.0 (do not push exposure: dim the lights instead) |
| Lamps | none | none | 3 OmniLight3D `#ffc98a`, energy 1.6, range 9 m, at 3.3 m; the bench SpotLight3D as in `yard_site.gd` |

### What to match (sRGB, sampled from the frames)

| | Day | Dusk | Night |
|---|---|---|---|
| Sky, top of frame | `#7b9ec8` | `#dce2ed` (bright cloud) | `#213f65` |
| Slab in the key | `#533f39` | `#5e4648` (in the shaft) | `#272834` |
| Slab in shade | `#242c3f` | `#262739` | `#141826` |
| Street asphalt | `#252326` (too dark, see below) | `#231d24` | `#181925` |
| Brick across the square | `#584745` | `#46312b` | `#1b2438` |
| Lumi's shell (her shaded back) | `#a89c8e` | `#3f4f68` | `#52637b` |

The rule the numbers serve: shade is never grey. In every hour the shadow side is bluer than the lit side by a clear step
(day `#533f39` against `#242c3f`), and puddles show the sky's colour, not the ground's.

## Haze

Round 1 used a scattering volume over the whole town. In round 2 a full-frame volume cost more render time than
everything else in the frame, and it was also the cause of the "snow". The haze is now in the shaders
(`add_shader_haze()`): every surface fades toward a haze colour with its distance from the camera, `1 - exp(-k d)`, and
the haze colour is warm and bright toward the sun and dim and cool away from it. It costs nothing to render.
What it cannot do is shafts of light in the air. `--vol-haze` brings the old volume back.

## Weak points, honestly

- **Day**: the street asphalt is near black (`#252326`; the art direction's lit asphalt is `#55453d`) and the slab is
  darker than "paving" `#8c7671`. The frame as a whole sits about half a stop under the day band. The cloud layer is
  stretched into streaks. A re-render with exposure near +0.15 and a lighter asphalt would fix the first two.
- **Night**: the slab mixes blue moon and warm lamp into a muddy brown-grey, and the lamp pools on the ground are faint.
  The script already holds stronger values for the next render (moon 0.32, lamps 150 / 110 W, exposure +3.1, wetter
  ground through `wet`); `play_night.jpg` was rendered with the values in the table above.
- **Dusk**: the far towers take the haze as flat orange cards with no windows to speak of. The far left of the frame is
  open ground to the horizon between two blocks. The ground band (38) is a shade under the art direction's 40.
- **The game camera makes Lumi small.** At fov 70 and 6.2 m she is about 6% of the frame's height. That is the game's
  camera, not a choice made here, but it means the first play frame is a picture of the ground.
- **Ivy** is one shaded quad per patch. From the yard it reads as ivy; near a wall it would read as a green stain.
- **Buildings** are still one kit: flat roofs, the same window in every bay, no doors you could open, no shop signs.
- **No ocean.** This yard is a square inside the town, as in the game's layout. `world_target.jpg` has the quay and the
  sea beside it; the harbour shots (S5 to S9) carry that, this set does not.
- **Samples**: the stills are 20 samples a pixel with OpenImageDenoise at 1920x1080 on one CPU thread (about 9 minutes
  each). Fine texture in the far town is the denoiser's guess.
- The sign's lettering is still Blender's built-in font.
- Nobody has compared these with the game on a GPU.

## Re-rendering

```
python3 art/ext/start/build_start_scene.py --look dusk --shot play --res 1920x1080 --samples 20 --out art/ext/start/renders/v2/play_dusk.jpg
python3 art/ext/start/build_start_scene.py --look day   --shot play --res 1920x1080 --samples 20 --out art/ext/start/renders/v2/play_day.jpg
python3 art/ext/start/build_start_scene.py --look night --shot play --res 1920x1080 --samples 20 --out art/ext/start/renders/v2/play_night.jpg
python3 art/ext/start/build_start_scene.py --look dusk --shot wide --res 1600x900 --samples 16 --out art/ext/start/renders/v2/wide_dusk.jpg
python3 art/ext/start/make_board_v2.py
sh art/ext/opening/source/start/render_s10.sh      # the hand-off shot, see art/ext/opening/film/README_start.md
```

New flags: `--threads N` (default 1), `--guide 0..1` (the amber guide), `--border x0,y0,x1,y1` (render part of the frame),
`--bare` (ground, Lumi and light only: a light test in 15 s), `--vol-haze`, `--anim s10 --frames a-b --frames-dir DIR`.
`--shot play` is now the game camera; round 1's hand-set camera is `--shot play_r1`. Round 1's own frames in `renders/`
were made by the older script and are not reproduced by this one.
