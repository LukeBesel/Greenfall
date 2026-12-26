# film3: the landing (shots 13-21), round 3

Made by the "landing" helper on 9-10 Dec 2026 for `docs/ext/opening_round3.md`: the pod comes down in the game's own
start yard, and the last frame is the game camera in that yard. Every clip is 960x540, 24 fps, H.264 yuv420p crf 20,
exactly the shot table's length; no letterbox, no subtitles. No frame is interpolated. Nobody has watched the clips
play or heard them with the music: they were judged as stills, contact sheets and close-up strips.

One yard for all nine shots: `art/ext/start/build_start_scene.py --look dusk` (the game's layout: pad, bench, lamp,
junk heaps, the town round it) with `source/landing3/land.py` run inside it as a driver. The driver builds the crash
after `story/crash_site.gd`: THE pod (`source/shared/pod.py`, no legs) scorched and sooted, sunk 14 cm and leaning
back, a torn panel with a hanging wire, a 9.5 m scorched furrow with lips of thrown dirt and a ring banked round the
pod, clods, broken slabs, the kerb stones and barrier it went through. Lumi is the film model
(`lumi/build_lumi.py`) at 0.88 against the pod in every shot. One line through the yard: pod, door spot, the spot
where the game starts (5.4 m short of the bench), the bench.

| File | Length | What happens |
|---|---|---|
| `13_sky.mp4` | 4.0 s, 96 f | Low over the roofs at dusk. The pod comes in overhead as a fireball with a dark smoke trail and falls away toward the yard. |
| `14_impact.mp4` | 4.8 s, 115 f | From the kerb, low, looking up the line of its fall. It comes at us and hits at 2.2 s (the music's 76.5 s hit): flash, dirt, slab shards and embers thrown up, a dust wave that rolls over the camera. |
| `15_dust.mp4` | 4.2 s, 101 f | Quiet. The dust thins round the half-sunk, leaning pod; thin smoke from its top; the torn panel sparks. |
| `16_hatch.mp4` | 5.6 s, 134 f | The dark cabin, hanging tilted. Lumi strapped in the cradle, visor black, the tray of seedlings beside her, one red low-battery lamp pulsing on the wall. Her eyes flutter at 1.5 s, open at 2.0 s (her other lights follow), the head comes up off the strap, one blink, a look down at the tray and back to the door. Slow push-in. |
| `17_look.mp4` | 5.6 s, 134 f | Through her eyes. The hatch clunks a hand's width at 0.55 s and jams; it works at the jam three times, gives at 1.95 s and falls open into the thrown dirt (one bounce). The first light blooms and settles; she looks left, right, and far, to the old workbench. |
| `18_voice.mp4` | 6.3 s, 151 f | Lumi outside the door, low angle, the smoking pod behind. At 0.3 s the static: a start, the antenna flickers, the head comes up to the sky she fell from, she rises a little; at the end the head sinks. |
| `19_bench.mp4` | 8.0 s, 192 f | From beside her path. The head finds the bench, the body follows, she leans into a glide across the pad (2.6-6.0 s) and settles; the camera pans with her from the pod to the bench. At 6.3 s (the voice cut off) the head sinks, then comes up to the bench. |
| `20_alone.mp4` | 2.6 s, 62 f | High and wide, drawing back: small Lumi on the pad, the pod and its furrow, the dead town, the low sun. |
| `21_handoff.mp4` | 3.4 s, 82 f | Low at her left; the camera swings behind her and rises (0.15-2.35 s, ease in-out cubic) into the game camera: fov 70 vertical, 6.2 m, pitch -0.32 rad, focus 1.1 m over her feet, Lumi at the game's start spot facing the bench. From 2.45 s the one amber guide column comes up at the bench. The last 24 frames hold still (only dust motes move). |

## How they are made (scripts in `../source/landing3/`)

- `land.py` (driver, bpy 5.3, Cycles CPU, 1 thread, 12-20 samples + OIDN): `mode=jobs` renders one wide, oversized
  plate per shot (before / after the crash); `mode=lumi` renders Lumi alone in a plate's camera (transparent film, the
  pod a holdout, a border render); `mode=full` renders whole frames (the hand-off's glide, 58 frames); `mode=fg
  shot=look` renders the cabin, the falling hatch and the crash dirt as seen from the cradle (transparent, at 60 %
  size); `mode=fg shot=hatch` renders the cabin shot whole (round 2's `ground/s07_eyes.py` set-up, in the crashed
  pod: a cut-away shell, harness, tray, its own small lights).
- `fx.py` + `comp.py SHOT [--encode]`: per frame, the plate, the layer over it, the drawn effects anchored in world
  space through the plate's camera (smoke plumes, the crash's dust field, debris, sparks, motes, the guide column),
  then a hand-held 2.5D camera cut out of the plate (pan, tilt, roll, zoom), a toe and a knee (no crushed blacks, no
  clipped whites: every clip measures 0.00 % of both), encode and poster.
- `render_all.sh`: the order of the renders (each step skips frames that exist). `sheet.py`: contact sheets.
- Frame times on the shared CPU: plates 3-11 min each; Lumi layers 7-17 s; hand-off frames 85-150 s; cabin frames
  75-100 s; look foreground 55-85 s.

## Honest weak points

- **Plates, not moving cameras** in 13, 14, 15, 17, 18, 19, 20: the camera turns and zooms inside one still render, so
  there is no parallax; only 21 is a true moving camera. 19's pan is 46 degrees across a 112 degree plate and ends at
  the plate's edge: the bench sits at the left edge of the last frames, cut by the frame, where a director would
  want it a little further in.
- **Lumi's layer has no real shadow** in 18 and 19: the ground under her is in the buildings' shade, so it is a drawn
  soft patch and a little cyan from the thrusters (19), not a cast shadow. In 19 she is in open shade the whole way:
  correct for the yard at that hour, but she is flatter there than in 18.
- **16**: the cabin is brighter than "dark" in a strict sense (the two lamp strips stay on at a third of their power
  so the tray reads); the camera looks in through a cut-away door side and the cut edges are buried in a drawn
  vignette. The low-battery lamp's pulse is mixed in 2D from two renders of the first frame, so its red light does
  not follow her head as it moves. The seedlings are simple (a stem and two leaves each) and sit at the lower left
  edge.
- **17**: the cabin round the door is plain flat wall, darkened in the comp to a frame; the ramp's inner face is a
  clean pale panel with four treads, no scorching. The foreground was rendered at 60 % size and scaled up (it is the
  soft, near part of the picture, but it is softer than the yard). Two black patches where the furrow's rim dips
  under the slabs are keyed out in the comp. Her "looking around" is a camera turn of a few degrees, limited by the
  plate.
- **14**: the debris, dust and fire are drawn 2D sprites over two plates (before / after), cross-cut at the flash; the
  pod itself is a fireball until the dust hides it, so the ploughing of the furrow is not seen, only its result.
- **13**: the far town is plain brick boxes in haze; the pod is a drawn fireball and trail.
- **20 to 21**: 20 looks from behind the pod toward the sun, 21 starts at her left side; both are true to the layout,
  but the cut crosses a wide angle.
- **21**: the guide is a drawn column of light (7.5 m, soft, no ring), not a rendered light: it puts a small glow on
  the bench top but lights nothing else. The game's own beam may differ in width and height.
- Smoke from the pod is in 15, 18, 19, 20 but not in 21 (the pod is behind the game camera there) and not in 17.
- The hits and beats were timed by numbers only (the 76.5 s hit is at 2.2 s of shot 14).
- Lengths are whole frames at 24 fps, the nearest to the table: 4.8 s is 115 f (4.792 s), 4.2 s is 101 f (4.208 s),
  5.6 s is 134 f (5.583 s), 6.3 s is 151 f (6.292 s), 2.6 s is 62 f (2.583 s), 3.4 s is 82 f (3.417 s). The nine
  clips together are 1067 frames, 44.458 s, against the table's 44.5 s (one frame short).
- 16 was rendered by two processes that met at frame 111 (rendered twice, the same picture); 16 and 17 have not been
  checked frame by frame, only on sheets of nine.

## Polish pass, 11 Dec 2026: the yard buried in trash

The owner: "when he lands the ground hardly has trash on it". The yard and the town round it are now dressed after
`art/concept/world_target.jpg` by `source/landing3/trash.py` (run by `land.py` after the crash is built; `trash=0` turns
it off), and every shot that shows the ground was rendered and comped again (`source/landing3/render_v4.sh`, scratch
`/tmp/gf3/landing/v4`, `GF3_LAND` points `comp.py` there): 13, 14, 15, 17, 18, 19, 20, 21. 16 (the cabin) is unchanged.
Same lengths, cameras, Lumi, light and comp as before.

- **Big heaps, each of one kind first** (bags, boxes, screens, tyres, appliances, bottles, mixed): a low core of packed
  rubbish (dark Voronoi fragments of black bag, wet card, grey plastic, grime; the core alone would read as dirt, so the
  props cover most of it) with real props on the slope, a second layer on top, small things spilling round the foot,
  cables. 25 heaps by hand round the pad (outside the kerbs, spilling in) and 7 lower ones on the pad either side of her
  path; in the streets, heaps found by rays: against walls first (long side along the wall, crest at the wall, up to
  2.4 m), a few in the open; the middle of a street mostly clear. Drifts and single pieces across the pad and the
  streets, more toward the edges. About 6400 instances in the yard and town (2200 in the yard); 13 dresses the far
  town too (about 33 000 pieces in all, heaps along the walls and in the open).
- **Pieces**: `art/models/junk/junk_kit.glb` (its baked atlas: CRT monitors, PC cases, keyboards, open and crushed boxes,
  paper piles, tarp heaps, e-waste, PET bottles, crushed cans), Poly Haven props (trash bags, compost bags, cardboard
  boxes, crates, TVs, microwaves, stoves, laptops, tyres, rims, barrels, jerrycans, gas bottles, a generator, bottles,
  cans, cleaners, boots, gloves...), procedural paper and card sheets, cables, mattresses, fridges, washing machines and
  three wrecked cars (rusted, no glass, flat tyres). Every piece rests on its lowest corner and is pushed a little into
  the ground or the heap; tyres mostly lie flat.
- **Clear ground**: the pod's ring and furrow, the path from the door to the bench (1.35 m each side, only flat litter at
  its edges), the bench and the game's start spot. The lines from the 18 and 19 plate cameras to Lumi are kept low
  (her layer is rendered alone and laid over the plate), so nothing stands in front of her.
- **The furrow**: before the crash (14's first half) 150 pieces lie across its line; after, the same pieces are shoved to
  its lips and into the ring, tipped over, some gone. In 14 the comp also throws trash: about 50 tumbling pieces of
  card, paper, black bag, cans, bottles, grey shells and crate slats (`trash_flung` in `comp.py`), lit on one face as
  they turn, the light ones hanging in the air.
- 18 and 19 were rendered with `litter=1`: low litter (lying cans, bottles, keyboards, paper, card) between those two
  cameras and her path, under the line to her, so their foregrounds are not bare. Those few dozen pieces are not in
  the other shots.
- `art/ext/start/renders/v3/yard_trash_wide.jpg` (1920x1080): the dressed yard from high over its south-east corner.
- Times on the shared CPU (one thread): the yard builds in 100-115 s (the dressing 30-55 s; 13's far town, 33 000
  pieces, takes 11 min to dress); plates 2-6 min (the 1920x1080 still 11.5 min); hand-off frames 95-120 s (58 frames, two processes).
- `build_start_scene.py` is not changed (its modes work as before); the dressing lives in the driver, on by default, so
  `render_all.sh` now also renders the dressed yard (`trash=0` in its dargs gives the old bare one).

Weak points of the pass: the dressing is generated, not placed piece by piece; seen close, a heap is props on a dark
mound, and some pale appliances and boxes stand out at dusk. The foreground of 19 (between the camera and her path)
has only low litter, because her layer would sit in front of anything taller there. In 13 the trash in the streets
is small and dark under the roofs (heaps along the walls, drifts in the open): the town reads as dead and littered,
but from that height the roofs still dominate.
`greenfall_opening_v3.mp4` and its sheet were not rebuilt in this pass: they still hold the old 13-21. Lumi's layers (18, 19) and the look
foreground (17) are the round-3 renders laid over the new plates, so their shading does not know about the heaps.
The flung trash in 14 is drawn 2D, like the other debris.
