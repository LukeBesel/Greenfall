# film3: the space shots (1, 3, 6, 7, 10, 11, 12), round 3

Made by the "space" helper on 9 Dec 2026 for `docs/ext/opening_round3.md`: the game's own story, the ark hit by a
meteor storm and WREN sending Lumi down in the pod. Every clip is 960x540, 24 fps, H.264 yuv420p crf 20, exactly the
shot table's length; no letterbox, no subtitles. No frame is interpolated: each is rendered or composed at its own
time. Nobody has watched the clips play or heard them with the music: they were judged as stills and contact sheets.

| File | Length | What happens |
|---|---|---|
| `01_planet.mp4` | 7.4 s, 178 f | Dead Verdance from high orbit at sunrise, the ark a small dark shape low on the right. Up from black by 0.5 s; the sun breaks the haze at about 2.3 s; the wordmark comes in on the 2.5 s hit over 1.0 s and holds to the cut. |
| `03_ark.mp4` | 7.6 s, 182 f | The ark from off its starboard bow, the camera sliding aft along it and closing: rows of small warm windows down the flank, the garden dome lit from inside, pale engine light, the planet's limb below. Calm. |
| `06_storm.mp4` | 5.8 s, 139 f | Wide, from astern and to starboard. Meteors come down across the frame from 0.2 s, near ones, a body of them a few hundred metres off, thin scratches far below where they reach the air. One clips the starboard wing at 1.95 s (flash, sparks, debris, a puff of dust), the alarm comes on at 2.25 s (red strip lights pulsing, two beats and a rest), another hits the port wing at 3.55 s. The two that will find the engines and the dome are on their way at the cut. |
| `07_hit.mp4` | 2.9 s, 70 f | Close on the stern from above. A meteor hits the engine block at 0.25 s: flash, sparks, plates thrown off, the engine light sputters and is gone by 0.65 s, fire from the block and two nozzles, grey-brown smoke. On the music's hit (0.5 s) a second one breaks the dome: flash, glass, then the garden's air and leaves stream out of the hole. Most windows go out. |
| `10_release.mp4` | 5.8 s, 139 f | Under the keel, looking aft along the rack (five pods and the one that goes). Fire and smoke astern at the top left, the alarm's red, air and leaves from a split seam in the flank. At 1.1 s the clamp's jaws snap open, a breath of gas; the pod hangs a beat, drops, and falls away astern toward the planet, small but in frame at the cut. |
| `11_apart.mp4` | 5.0 s, 120 f | From beside the falling pod (large, lower left), looking back up at the ark's belly: it fills the sky, then sails on and shrinks to the upper right, its stern burning and smoking, air and leaves bleeding from its flank, the empty cradle in the rack. |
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
for k in 03 06 07 10 11 12; do python3 render3.py $k $S/fg$k; done         # resumable
for k in 03 06 07 10 12; do python3 comp3.py $k $S/fg$k $S/o$k --plate $S/pl$k --mp4; done
python3 comp3.py 11 $S/fg11 $S/o11 --mp4                                   # shot 11 looks up: stars only
```

FRAMETIMES

## Honest weak points

WEAKPOINTS
