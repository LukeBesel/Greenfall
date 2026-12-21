# film: the space half (S1-S4), round 2

Shots S1 to S4 of "Landfall" (`docs/ext/opening_storyboard.md`), made by the "space" helper on 9 Dec 2026.
Every clip is 960x540, 24 fps, H.264 yuv420p crf 20, exactly the storyboard's length. No frame is interpolated:
each one is composed or rendered at its own time. No letterbox is burned in (the film's code adds the 2.39:1 bars);
the action sits inside the bars. Nobody has seen these on a real screen or with the music: they were checked as
stills and contact sheets only.

| File | Shot | Length | What it is |
|---|---|---|---|
| `s01_black.mp4` / `.jpg` | S1 BLACK | 4.0 s, 96 frames | Black; from 2.5 s S2's own star field comes up to 30 %. Its last frame is S2's first, so the cut is invisible. |
| `s02_limb.mp4` / `.jpg` | S2 LIMB | 8.0 s, 192 frames | Sunrise over Verdance's limb: the sun breaks through the haze at 2.5 s (film 6.5 s), the lit crescent floods in, the ark drifts left low in the right third, a 3 % push. The wordmark is in from 2.0 s over 1.5 s and out from 6.5 s over 1.0 s (film 6.0 / 10.5 s). |
| `s03_keel.mp4` / `.jpg` | S3 KEEL | 6.0 s, 144 frames | Under the ark's keel: six pods in the rack; at 1.5 s the jaws of one cradle snap open, the pod hangs a beat, drops straight out of the cradle and falls away ahead and down, shrinking toward the planet (130 px tall in the rack, about 18 px on the last frame, in frame to the end); the camera tilts down with it for 2.5 s and lets it go. |
| `s04_descent.mp4` / `.jpg` | S4 DESCENT | 7.0 s, 168 frames | Beside the pod as it falls from above the tops into the cloud deck (in at 0.8 s), through a sunlit cleft (1.6-2.1 s), into the dark base (2.3-3.2 s) and out at about 3.3-3.5 s onto the coast with the curved harbour town on a dark sea; the shield glows orange, thin grey smoke trails; dip to warm off-white over the last 0.4 s. |

## How each shot is made (scripts in `../source/space/`)

- **The pod** in S3 and S4 is THE pod: `../source/shared/pod.py`, `build_pod(legs=0.0)`. Nothing else stands in for it.
- **S4** is three layers per frame, put together in linear light by `s4_comp.py`:
  1. `s4_clouds.py`: the cloud and the ground, by a small numpy ray-marcher. Cycles' procedural volumes took 3 minutes
     a frame at quarter size on one thread, so the cloud is marched here instead. It is real 3D, not cards: two voxel
     grids in the air's frame (the deck the pod falls through, 12 m voxels; broken cumulus far below, 60 m voxels),
     density from periodic fractal noise, lit once (sun transmittance marched through the grid, cool sky from above,
     warm bounce from below). The camera's rays are marched through them every frame and end on the painted coast
     (`s4_ground.py`: a 36 km map with the bay, breakwaters, piers, the ring-and-radial town, fields, a low sun through
     broken cloud painted in). Near the camera the march is repeated six times across a 1/48 s shutter, so near
     cloud streaks; the shield's glow lights the cloud round it.
  2. `s4_pod.py`: the pod pass in Cycles (16 samples + OIDN, transparent, scene-linear): the pod trimmed 14 degrees so
     its shield shows, an emissive skin and a shock layer on the shield, the smoke trail. Its sun and ambient follow
     what the pod meets in the cloud grid (`s4_light.json`).
  3. `s4_comp.py`: back cloud, pod, a soft bloom from the hot shield only (no flare), front cloud, one tone curve,
     a little grain, the dip to `[1.0, 0.92, 0.82]`.
  Numbers of the shot (flight path, camera, timing) are in `s4_shot.py`.
- **S2** is round 1's limb scene (`../source/orbit/orbit_scene.py`, loaded by `orbit_r1.py`) rendered once as
  scene-linear plates by `s2_limb.py` (sun lamp alone, haze glow, the haze's forward-scatter lobe, the ark) and
  animated by `s2_post.py`: light adds linearly, so the sunrise is the plates re-weighted per frame before Blender's
  own AgX; the push is a re-sample of the planet layer about the planet's centre (the stars stay put); the sun's
  disc, its small halation, the stars and the wordmark are drawn per frame. A full 3D render of this scene took
  30-40 s a frame on the shared machine; the plates took 5 minutes in all.
- **S1** comes out of `s2_post.py --s1`: the same star plate.
- **S3**: `s3_plate.py` renders Verdance 300 km below once, wide (round 1's keel set-up without the ark);
  `s3_fg.py` renders the keel, the rack, the six pods and the jaws every frame (Cycles, 12 samples + OIDN,
  transparent); `s3_post.py` re-projects the plate for the camera's tilt (exact, the camera only turns), slides the
  ground slowly aft with a depth-scaled warp, puts the stars behind and the foreground over, through AgX.

## Rebuild

```
S=/tmp/gf2/space; F=art/ext/opening/film; cd art/ext/opening/source/space
python3 s4_ground.py $S/ground.png 4096
python3 s4_clouds.py $S/s4c                       # writes $S/s4_light.json first
python3 s4_pod.py $S/s4p
python3 s4_comp.py $S/s4c $S/s4p $S/s4o --mp4 $F/s04_descent.mp4 --poster-frame 118    # after s4_clouds.py (the pod pass reads s4_light.json)
python3 s2_limb.py $S/s2pl
python3 s2_post.py $S/s2pl $S/s2o --s1 $S/s1o --mp4 $F
python3 s3_plate.py $S/s3pl
python3 s3_fg.py $S/s3f
python3 s3_post.py $S/s3pl $S/s3f $S/s3o --mp4 $F
```

Every Cycles render takes `$S/render.lock` (one render at a time), one thread.

## Render settings and frame times (one thread each, machine shared with two other helpers)

| Pass | Settings | Time a frame |
|---|---|---|
| S3 foreground (`s3_fg.py`) | Cycles CPU, 12 samples + OIDN, 960x540, transparent | 5-11 s |
| S3 planet plate (`s3_plate.py`) | Cycles CPU, 16 samples + OIDN, 1440x810, once | 4 min |
| S3 compose (`s3_post.py`) | numpy + Blender's AgX | 0.6 s |
| S4 cloud and ground (`s4_clouds.py`) | numpy ray-march at 480x270 (ground at 960x540), 6 shutter samples near, 2 far | 9-21 s |
| S4 pod (`s4_pod.py`) | Cycles CPU, 16 samples + OIDN, 960x540, transparent | 5-18 s |
| S4 compose (`s4_comp.py`) | numpy | 0.7 s |

Values, every fourth frame of the finished clips: S3 at most 0.21 % at or under level 2 (the black of space, with grain) and 0.02 % clipped; S4 0.00 % and 0.00 %
(not counting the dip to off-white at the end, which is the storyboard's).

## What changed after the machine restart (04:26 UTC) and what was reused

- The restart killed the renders. All the S3 foreground frames and S4 pod frames were on disk and whole (every `.npy`
  loads, right size). The S4 cloud frames were from three versions of `s4_clouds.py`; frames 25-88 were rendered again
  with the final script, and the pod frames 53-104 again with the final light table (`s4_light.json`).
- **S3**: in the first cut the pod fell out of the bottom of the frame by 4.0 s and the last 1.8 s showed the rack and
  the planet with nothing happening. `s3_shot.py` `pod_state` now sends it ahead and down (`AWAY`) once it is clear of
  the cradle, so it shrinks toward the planet as the storyboard says. The camera move is unchanged (its `settle` is now
  a constant), so the plate and frames 0-55 were kept; frames 56-143 were rendered again.
- **S4**: after the reveal the coast was washed in a warm brown haze and the sea read as mud. The air under the deck is
  now a thinner, slightly cool haze (`s4_clouds.py` `--haze`, `--hazel`; defaults 0.50,0.51,0.54 and 85 km): the sea is
  dark blue-grey against the warm land and the shield's orange. Cloud frames 70-167 were rendered again.

## Honest weak points

- Nobody has watched the clips play: they were judged as stills, contact sheets and a frame-difference scan (S4's
  only jumps are at 2.3 s, where the pod goes into the dense base, and 3.3 s, the reveal; both are meant).
- **S4, 2.3-3.2 s**: nearly a second of plain dark grey fog round the glowing pod. It works as the dark beat before the
  reveal, but there is little in it that shows speed: the wisps are faint there.
- **S4 after the reveal** (3.5-6.6 s): the picture changes little. The coast is 6-7 km below and the fall covers 1 km,
  so only the camera's slow drift, the pod's sway, the glow and a few blurred wisps of scud move. A slow push or a
  faster fall would need all three passes rendered again.
- **S4 clouds** are marched at half size and are soft; the far cumulus at the top of the frame reads as small dots.
  The cloud shadows painted on the ground do not match the cumulus over them. The harbour reads as a round lagoon with
  a ring-and-radial town behind it; no single building can be told apart from this height. A smudge of warm scud
  crosses the top right corner at 4-5 s (inside the bars at its lower edge).
- **S4 first frames**: at the low heat of the first half second the shield looks copper rather than graphite.
- **S3 planet**: the plate is soft (procedural cloud at 16 samples, denoised) next to the crisp pods; it reads as a
  far background a little out of focus. The ground's slide aft is a warp of one plate, not a second render.
- **S3 pod at the end**: from about 5 s it is under 30 px tall and falls into the ark's shadow, so it ends as a small
  grey shape, not a bright one. The top 69 px of the frame (part of the rack) are under the 2.39:1 bar.
- S2 and S1 are unchanged from the first pass.
