# film: the ground half (S5-S9), round 2

Shots S5 to S9 of "Landfall" (`docs/ext/opening_storyboard.md`), made by the "ground" helper on 9 Dec 2026.
Every clip is 960x540, 24 fps, H.264 yuv420p crf 20, exactly the storyboard's length. Every frame is its own Cycles
render (no frame interpolation, no held frames). No letterbox is burned in. Nobody has watched these as moving
pictures on a real screen or with the sound: they were checked as stills, contact sheets and frame-to-frame
difference numbers only.

| File | Shot | Length | What it is |
|---|---|---|---|
| `s05_harbour.mp4` / `.jpg` | S5 HARBOUR | 6.0 s, 144 frames | Aerial from over the water, 50 mm: the brick harbour town in low sun and haze, two cranes on the mole, the quay with its heaps, the sea on the left. The pod comes down small under its drogue, swinging a little. At 4.0 s (film 29.0 s) the chute lets go, tips over and goes slack in the wind, and the three retro flames light; their warm glow grows on the wet quay under the pod. The camera pushes in and tilts down with the pod; by the end the frame holds no horizon. |
| `s06_touchdown.mp4` / `.jpg` | S6 TOUCHDOWN | 3.0 s, 72 frames | Ground level, 21 m back, 40 mm, looking down the quay into the sun. The pod comes down on its burn, touches at frame 22, compresses 0.33 m on its legs, rebounds a little, stands. Low warm dust rolls out and thins; steam from the vents; a gull lifts off on the left and leaves the frame. |
| `s07_eyes.mp4` / `.jpg` | S7 EYES | 5.0 s, 120 frames | The dark cabin, 65 mm, straight on. The real Lumi in the cradle under two harness belts, visor dark (a dim reflection of the window row in the glass). At 1.2 s the cyan eyes fade on over 0.6 s; ear rings, chest frame and side lamps follow 0.2-0.6 s later; her head lifts a few degrees. At 2.8 s one soft blink (0.5 s, the eyes dim as they close). A warm streak of daylight from the hatch seam lies on the right-hand wall. 5 cm push-in. |
| `s08_first_look.mp4` / `.jpg` | S8 FIRST LOOK | 8.0 s, 192 frames | The hatch swings down, Lumi floats out and stops on the quay; the camera cranes up behind her and the harbour opens: wet asphalt with sky puddles, heaps, railing and sea on the left, cranes against the sun, the brick fronts on the right. |
| `s09_first_steps.mp4` / `.jpg` | S9 FIRST STEPS | 6.0 s, 144 frames | Low and close, the pod open behind. Lumi glides to a crushed red can and stops; at 2.0 s the thin cyan beam lifts it; where it lay a crisp square cell of clean dark wet asphalt shows in the grime. The camera rises and settles on the patch. |

## How they are made (scripts in `../source/ground/`, the pod in `../source/shared/pod.py`)

- `gset.py`: one harbour set for all five shots (quay, kerb, paving, brick fronts with set-in windows, back rows of
  houses, the mole with two cranes, breakwater, sea, heaps built from nameable things, litter, puddles), the painted
  sky (a numpy cloud field as the world's environment map, broken cloud with the low sun in a gap) and the render
  set-up. `gset.start()` builds **the real Lumi** by calling `art/ext/opening/lumi/build_lumi.py` (`assemble`,
  `materials`), scaled 0.88 so she passes the pod's 1.18 m door. Nothing stands in for her.
- `shots.py`: S5, S6, S8, S9. Everything moves on Blender keyframes (bezier, eased; the pod's fall, swing and settle
  are keyed per frame from small formulas). `python3 shots.py s8 --anim`; frames go to `/tmp/gf2/ground/<shot>/`.
  S5 in the film is `shots.py s5c --anim` (`s5` is an earlier, pinker look and `s5b` the final look at 6 samples;
  both are kept only as code paths).
- `s07_eyes.py`: S7. The whole pod is in the scene for light and reflections but hidden from the camera; the camera
  sees a copy of the shell with its door side cut away. The eyes are the film model's own eye picture, multiplied by
  a keyed level; the blink presses the picture flat about its middle, keyed by eye height a frame at a time.
- `encode.py`: frames to the clip and the poster, and the value check printed below.

## Render settings

Blender 5.3.1 as a Python module, Cycles CPU, `threads = 1`, at most two processes at once. 960x540, no adaptive
sampling, OpenImageDenoise (fast prefilter), fixed seed (the noise pattern does not change from frame to frame),
max 3 bounces (diffuse 1, glossy 2), fast GI with 1 AO bounce, indirect clamp 4, no caustics, AgX.

| Shot | Samples | Mean frame time | Look / exposure | Encode check (mean 0-255, worst frame at 0 / at 255, R/B) |
|---|---|---|---|---|
| S5 | 16 | about 23 s (two processes side by side) | AgX High Contrast, 0.0; depth haze in the shaders | mean 83, 0.03 % / 0.01 %, R/B 1.48 |
| S6 | 6 | 9.1 s | AgX Medium High Contrast, -0.8 | not re-measured in this session |
| S7 | 12 | 20 s | AgX Base Contrast, +0.7; `encode.py --lift 0.013` | mean 47, 0.00 % / 0.00 %, R/B 1.17 |
| S8 | 8 | 16.5 s (max 38 s) | AgX Medium High Contrast, 0.0 | not re-measured in this session |
| S9 | 5 | 8.7 s | AgX Medium High Contrast, +0.6 | not re-measured in this session |

Posters: S5 frame 36 (the wide, before the burn), S7 frame 100. S5 and S7 were re-encoded from complete frame sets
after a machine restart; every frame was opened and checked for size, and the frame-to-frame differences show no
jump where two render processes met.

**S6, S8 and S9 are under the brief's 16-32 samples** (5 to 8). They were rendered while the machine ran more
processes than planned, and the denoiser carries them. S5 was first finished at 5-6 samples too, then redone at 16
when time allowed: the difference is plain in the water (ripples instead of a smear) and in the window rows. The same
gain is there to be had for S6, S8 and S9: about 30 min, 55 min and 60 min of one core each at 16 samples.

## Honest weak points

- **Not watched in motion.** The checks were stills and numbers. Things that only show at speed (denoiser crawl on
  the fixed noise pattern, the feel of the chute's release, the weight of the touchdown) are unverified.
- **S5**: the pod is small (as the storyboard asks) and the retro flames are three plain white-orange cones; from
  this distance they read, but they do not flicker much. The slack chute is the rigid canopy tipped and squashed, not
  cloth: it reads as a canopy losing its air for two seconds, no more; it is still in the air when the shot ends.
  The sea is a grey-green under warm haze, but the frame is still warm overall (R/B about 1.5): the cool is in the
  roofs' shadows and the water only. The houses repeat (one facade kit, four or five widths), the back rows are plain
  boxes with roofs, and the far town dissolves into flat haze instead of ending in something (no church, no hills).
  The storyboard's breakwater is only in the first second, top left. Trash on the quay reads as heaps and pale
  scraps from the air, not as nameable things. Last frame: no horizon, three fifths of the frame is water.
- **S6**: the warmest and most monochrome of the five (sand-pink sky, brown ground); the sun is a soft white blob in
  a gap, not a disc behind cloud; the dust is thin layered cards, low and brief; the gull is small and simple. At 6
  samples the wet ground is smeared by the denoiser.
- **S7**: brighter than "dark cabin" suggests: it was lit so that nothing sits at 0, and the cabin's padded walls
  are clearly visible from the first frame. The daylight is a warm streak on the wall from a seam the camera cannot
  see (the hatch is behind the camera), not a visible line at the seam. The eyes' first frame (frame 30) comes in as a
  dim flat disc rather than growing from nothing. The teal print on her chest plate is in frame before the eyes
  open, so "the first cyan in the film" is true of light, not of paint. The harness is two flat belts and a buckle.
  The black rubber of her bezel renders at 0; the encode lifts the toe by 1.3 % to keep it off 0.
- **S8**: the heaps are small and far apart for a world drowned in trash, and the nearest ones are still boxy; the
  sun's reflection on the wet quay is large and close to clipping; the house fronts repeat; Lumi is small in the
  final framing. 8 samples.
- **S9**: the grime on the asphalt is a procedural pattern whose worm-like blotches repeat visibly at this distance;
  the clean cell is a hard-edged square (that is the game's cell, but in a film frame it looks pasted on); the quay
  around Lumi is nearly empty, which fits "clear ground between heaps" but looks sparse next to S8. No depth of
  field (it boiled at 5 samples).
- **Continuity between the shots**: S5 ends with the pod 5 m up, falling at 3.5 m/s and slowing; S6 starts with it
  4 m up falling at 6.9 m/s. The heights join, the speeds do not (the pod speeds up across the cut). The released chute is not seen
  again in S6 or S8. Heaps differ a little between shots where one would have blocked a camera (S6 drops one heap).
- **The pod's scale**: Lumi is scaled to 0.88 of the film model in every ground shot to pass the hatch. Other
  helpers' shots with Lumi next to the pod should use the same factor (`gset.LUMI_SCALE`).
