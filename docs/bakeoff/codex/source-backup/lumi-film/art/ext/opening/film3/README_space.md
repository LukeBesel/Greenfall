# film3: the space shots (1, 3, 6, 7, 10, 11, 12), round 3

Made by the "space" helper on 9-10 Dec 2026 for `docs/ext/opening_round3.md`: the game's own story, the ark hit by a
meteor storm and WREN sending Lumi down in the pod. Every clip is 960x540, 24 fps, H.264 yuv420p crf 20, exactly the
shot table's length; no letterbox, no subtitles. No frame is interpolated: each is rendered or composed at its own
time. Nobody has watched the clips play or heard them with the music: they were judged as stills and contact sheets.

| File | Length | What happens |
|---|---|---|
| `01_planet.mp4` | 7.4 s, 178 f | Dead Verdance from high orbit at sunrise, the ark a small dark shape low on the right. Up from black by 0.5 s; the sun breaks the haze at about 2.3 s; the wordmark comes in on the 2.5 s hit over 1.0 s and holds to the cut. |
| `03_ark.mp4` | 7.6 s, 182 f | The ark from off its starboard bow, the camera sliding aft along it and closing: rows of small warm windows down the flank, the garden dome lit from inside, pale engine light, the planet's limb below. Calm. |
| `06_storm.mp4` | 5.8 s, 139 f | Wide, from astern and to starboard. Meteors come down across the frame from 0.2 s, near ones, a body of them a few hundred metres off, thin scratches far below where they reach the air. One clips the starboard wing at 1.95 s (flash, sparks, debris, a puff of dust), the alarm comes on at 2.25 s (red strip lights pulsing, two beats and a rest), another hits the port wing at 3.55 s. The two that will find the engines and the dome are on their way at the cut. |
| `07_hit.mp4` | 2.9 s, 70 f | Close on the stern from above. A meteor hits the engine block at 0.25 s: flash, sparks, plates thrown off, the engine light sputters and is gone by 0.65 s, fire from the block and two nozzles, grey-brown smoke. On the music's hit (0.5 s) a second one breaks the dome: flash, glass, then the garden's air and leaves stream out of the hole. Most windows go out. |
| `10_release.mp4` | 5.8 s, 139 f | Under the keel, looking aft along the rack (five pods and the one that goes). At the top left the starboard engine burns: flame, grey smoke streaming down and away under the wing; beside it the garden's air and leaves jet from a split seam in the hull's chine. The alarm's red beats on the rack and the pods (two beats and a rest). At 1.1 s the clamp's jaws snap open, a breath of gas; the pod hangs a beat, is pushed off, and coasts away astern toward the planet: about 36 m off and 38 px tall at the cut, low in frame. |
| `11_apart.mp4` | 5.0 s, 120 f | From beside the falling pod (large, lower left), looking back up at the ark's belly: it fills the sky, then sails on and shrinks to the upper right, its stern burning and smoking, air and leaves bleeding from its flank and from the chine seam of shot 10, the rack still red, the empty cradle in it. |
| `12_reentry.mp4` | 4.5 s, 108 f | Beside the pod over the planet's limb, about 105 km up. The shield begins to glow at 0.4 s; by 3.5 s it is white-gold with an orange wake streaming back and flecks burning off; the camera bucks more and more. The last 0.6 s dip to warm off-white (the game's `fade_col`). |

## How they are made (scripts in `../source/space3/`)

One small pipeline for shots 3, 6, 7, 10, 11, 12:

- `shots3.py`: every shot's numbers in one place (no bpy): camera, the ark's state over time (window power, alarm
  level, thrust, the breach, the fire's light, flashes), debris, meteors, and the drawn effects.
- `ark3.py`: the film ark. Round 2's re-materialled `art/models/ship/ark.glb` plus: straight-edged hull plating with
  seams and grime (object space, the same seam width on any slope); rows of small warm windows down the flanks (a
  shader mask with a power level, they go out one by one); the dome as real glass over a lit garden, with three panes
  that can be knocked out and crazing round the hole; hot nozzle discs and short pale plumes; the glTF's strip lights
  warm in peace and red in the alarm; lamps for the alarm's splash, the fire and one movable flash / meteor light.
- `render3.py SHOT DIR`: the foreground pass in Cycles (transparent film, scene-linear, 6-8 samples + OIDN, one
  thread), then a one-sample depth pass of the same frame (a material override that emits the view depth). Debris
  (hull plates, glass) and pods (THE pod, `../source/shared/pod.py`) are real geometry in this pass. Resumable: a frame
  whose two `.npy` files load is skipped.
- `plate3.py SHOT DIR`: the planet 300 km below (105 km for shot 12), round 1's planet and round 2's keel set-up,
  rendered once per shot, wide. The planet is so far off that only the camera's turning matters, so `comp3.py`
  re-projects the plate exactly for each frame and slides the ground aft (a depth-scaled warp).
- `fx3.py` + `comp3.py SHOT FG_DIR OUT_DIR --plate DIR --mp4`: per frame, the plate, the foreground over it, then the
  effects drawn in numpy in linear light and tested against the depth pass: smoke (lit, lumpy sprites, far to near),
  flame (many overlapping soft glows along each tongue's path; it shines through the smoke in front of it), the vented
  air and leaves, sparks, meteors (a white-hot head, a short orange tail, a few shed sparks; no flare), impact flashes;
  a small halation of what is truly hot; Blender's AgX; stars (round 1's catalogue) where nothing covers them; grain.
  Every particle's place is a closed-form function of the frame's time, so any frame can be made on its own.
- `reentry3.py`: shot 12's heat skin and shock layer on the pod (after round 2's `s4_pod.py`).
- `s01_post.py`: shot 1 is round 2's limb plates (`../source/space/s2_limb.py`) re-timed (`s2_post.py` with new timings).

## Rebuild

```
S=/tmp/gf3/space; cd art/ext/opening/source/space3
GF_SCRATCH=$S python3 ../space/s2_limb.py $S/s2pl && python3 s01_post.py $S/s2pl $S/o01 --mp4 ../../film3
for k in 03 06 07 10 12; do python3 plate3.py $k $S/pl$k; done            # about 5 min each
for k in 03 06 07 10 11 12; do python3 render3.py $k $S/fg$k; done         # resumable; --from A --to B to split a shot over two processes
for k in 03 06 07 10 12; do python3 comp3.py $k $S/fg$k $S/o$k --plate $S/pl$k --mp4; done
python3 comp3.py 10 $S/fg10 $S/o10 --plate $S/pl10 --mp4 --poster 62      # (the loop's line again, with the poster frame)
python3 comp3.py 11 $S/fg11 $S/o11 --mp4                                   # shot 11 looks up: stars only
python3 sheet3.py $S/o10 $S/o10_sheet.jpg 8 2 720                          # a shot's contact sheet
```

## Frame times (Cycles CPU, one thread, 960x540, 6-8 samples + OIDN, the machine shared with two other helpers)

| Shot | Foreground + depth, median per frame | Notes |
|---|---|---|
| 03 | 13 s | 182 frames |
| 06 | 10 s | 139 frames |
| 07 | 19 s | 70 frames (the garden seen through broken glass) |
| 10 | 12 s | 139 frames; rendered three times (see below) |
| 11 | 10-12 s | 120 frames; rendered twice |
| 12 | 8 s | 108 frames |

A planet plate is about 5 minutes, once per shot. Composing a frame (plate, effects, AgX, stars, grain) is 2-4 s.
Shot 1 has no Cycles frames of its own beyond round 2's limb plates.

## What changed on 10 Dec (the second sitting)

- Shot 10 was finished. Its first full pass had the fire as a dim glow behind the hull, no smoke to see, the vent out
  of frame, lime-green dots for leaves, hardly any red, and the pod 80 m off and 17 px tall at the cut. Now: the smoke
  streams down into the open sky under the wing (`S10.SMOKE_DIR`); the vent is a second seam in the starboard chine,
  the one place this lens can see (`S10.VENT_AT`); leaves near the lens are small pointed ovals that turn
  (`fx3.leaves2_draw`, `vent(..., near=True)`); six red lamps down the rack beat with the alarm (`S10.RED_AT`,
  `build` / `animate`; the ark's own keel lamps sit inside the pods' tops and light nothing); the pod is pushed off
  and coasts at a steady speed, staying in frame (`S10.pod_state`); the sea in the plate is warmed toward the brown of
  shots 6 and 7 (`S10.grade_bg`).
- Continuity pass over all seven as one contact sheet (`/tmp/gf3/space/seq_all.jpg`, scratch). The damage builds:
  whole and calm in 1 and 3, the alarm and two wing hits in 6, the engine block and the dome in 7, burning and venting
  in 10 and 11. The worst fault was the cut 10 -> 11: 11 had no jet from the seam shot 10 has just shown, no red on
  the rack, and its leaves were soft green balls. Shot 11 was re-rendered with the rack's red lamps and recomposed
  with the chine vent and the leaf shapes.

## Honest weak points

- **Nobody has watched these play.** There is no player here; every judgement is from stills and contact sheets. Flicker
  in the denoised 6-8 sample frames, the speed of the smoke and the rhythm of the alarm are unchecked in motion.
- **The ark is a low-polygon game model.** Plating, windows and the glass dome help, but the wings and nacelles are
  flat-sided, and in shot 11 the belly is large, pale and plain.
- **The damage is light and effects, not geometry.** No torn plates, no scorch marks on the hull, no hole in the
  engine block: fire, smoke, sparks, dead windows and three missing dome panes carry it. In 10 and 11 the hull
  beside the fire is as clean as in shot 3.
- **Smoke and fire are 2D sprites drawn over the render.** They are depth-tested and lit by a fixed rule, but they
  cast no shadow and take no light from the alarm; the flames are soft orange tongues, not a simulation. Smoke
  "streaming" in a vacuum is film logic.
- **Shot 10**: the red is strong on the pods' shaded sides at the beat (they read orange-red rather than warm white);
  the vent jet crosses in front of the wing strut and lays a pale haze over it; the fire's source leaves the top of
  the frame in the last second as the lens follows the pod down (the smoke and the vent stay); the pod is small at
  the cut (38 px). The dome itself cannot be seen from under the keel, so "venting from the dome" is the chine seam.
- **Shot 11**: the chine vent comes almost straight at the lens and reads as a soft white puff more than a jet; the
  alarm's red is faint once the ark is far.
- **The chine seam is not in shots 6 and 7** (it is on the belly, which neither shows), so nothing contradicts it,
  but nothing sets it up either.
- **Shot 12's planet is graded grey and cooler** beside the fire on purpose; next to the warm brown of 10 it is a
  visible change of colour across two cuts (11 is stars only).
- **Shot 1**: the ark is a few pixels; the title is the only event.
- **The planet plates** are one render each, re-projected: correct for a turning lens, but the clouds do not move
  over the ground.
