# film3: the vault shots (2, 4, 5, 8, 9), round 3

Made by the "vault" helper on 9-10 Dec 2026 for `docs/ext/opening_round3.md`: the inside of the ark's garden dome (the
seed vault), from the calm before the storm to Lumi leaving in the pod with the tray. Every clip is 960x540, 24 fps,
H.264 yuv420p crf 20, the shot table's length to the nearest frame; no letterbox, no subtitles. No frame is
interpolated. Nobody has watched the clips play or heard them with the music: they were judged as stills and contact
sheets (first, middle and last frames of every shot, and more round each action).

| File | Length | What happens |
|---|---|---|
| `02_window.mp4` | 6.5 s, 156 f | Lumi at the curved glass, one claw against it, looking out at brown Verdance; at 3.2 s her head and arm sink; at 4.7 s she turns away, head first, toward the planter table. Slow push in. |
| `04_tend.mp4` | 8.2 s, 197 f | Close on Lumi over the seedling tray on the low planter table, pots and a trowel in front, a lamp and the beds behind, the planet soft in the glass. Her left claw goes out to a seedling (0.5-1.6 s) and touches it twice (1.9-3.5 s, the seedling nods), back; the right claw the same (4.3-6.3 s); then both held over the tray and her head lifts a little (6.7 s on). Shallow focus, slow push in. |
| `05_omen.mp4` | 5.5 s, 132 f | Low and wide under the dome, Lumi at the tray facing us. From 0.5 s a bright streak crosses the glass from upper left to right and its light sweeps the room; at 0.7 s she starts, head up, and turns round to the glass (done by 2.0 s), leaning back to look up. Three more streaks from 2.6 s, further off; she backs away from the glass a little. Her back and one ear ring are toward us from 2 s on. |
| `08_breach.mp4` | 5.6 s, 134 f | The same room in the alarm: red beacons swelling, the lamps browned out. A pane high on the right is holed at the cut, cracks run out across it in jerks, it gives at 1.05 s and its shards go out; leaves and dust stream across the room to the hole all through, the plants lie over. Lumi flinches and looks at the hole, then at the tray; takes it at 1.8 s, lifts it, and from 2.5 s flies with it round the table and out past the camera, close, toward the pod. |
| `09_seal.mp4` | 5.5 s, 132 f | Through the bay's portal, the pod on its lift with the hatch down as a ramp. Lumi comes in from the right with the tray, up the ramp and in (1.2 s), turns to face the room she is leaving (her face and the seedlings in the doorway, 1.5 s); the hatch swings up and shuts at 1.7-2.5 s with a small bounce; at 3.3 s the lift lets go and the pod sinks down the shaft, the shaft's amber strips coming up; the last 0.4 s or so is the empty well. |

Poster `.jpg`: frame 70 (window), 60 (tend), 40 (omen), 40 (breach), 36 (seal).

## How they are made (scripts in `../source/vault3/`)

- `vault_set.py`: the room. A 5.2 m glass dome on sixteen ribs and three rings (after `story/space_stage.gd`
  `_build_vault` / `_build_garden`, the sill lowered to 0.55 m so Lumi can see over it and the table to 0.45 m), drawer
  wall under the glass, a ring of planter beds with Poly Haven plants, the planter table with the seedling tray (after
  `story/crash_site.gd` `_build_tray`), pots and a trowel, grow lamps and a pendant, the pod bay (a hooded alcove, a
  lift plate over a shaft, THE pod from `source/shared/pod.py`), four alarm beacons, the planet and stars outside. Lumi
  is `lumi/build_lumi.py` at scale 0.88 (round 2's).
- `vault_shots.py SHOT [--still F,..] [--frames A-B] [--scale PCT] [--encode]`: the five shots. A frame is three
  layers: an OUT plate (planet and stars, one still per shot), ROOM plates (the static room from the shot's fixed
  camera, one per light group so the lamps, the alarm and the streak's light are mixed per frame), and a per-frame FG
  pass in Cycles of what moves (Lumi, the tray, the pod, shards, leaves, dust; everything static is a holdout, and only
  the part of the frame the moving things cover is rendered). The camera's push and shake are done in 2D on the layers
  (the room moves more than the planet). Tone map: Blender's AgX, Medium High Contrast. A frame that exists is skipped,
  so a killed render picks up where it stopped. Frames in `/tmp/gf3/vault/<shot>/`.
- Cycles CPU, one thread per process, at most two processes. Plates 32 samples (adaptive), FG 14 samples adaptive
  (8 fixed for breach and seal, where the whole frame is live), OpenImageDenoise, 4 bounces. Render size 1056x594
  (1104x622 for breach and seal) so the 2D move has room.

| Shot | Plates | FG frame (median, with two other helpers on the 4 cores) |
|---|---|---|
| window | about 6 min | 21 s |
| tend | 6 min | 33 s (20 s when the machine was quiet) |
| omen | 5.5 min (three light plates) | 15 s |
| breach | 10 min | 23 s (13-50 s) |
| seal | 5 min | 45-60 s (full frame, the pod and the whole bay live); run as two processes over two frame ranges |

## Honest weak points

- **Nobody has seen them move.** All judging was on stills. The fast parts (the breach's leaves, Lumi's dash past the
  camera, the hatch) may read differently in motion.
- **08 breach**: the cracks are a Voronoi net of white lines; on a still they look a little drawn, like a graphic,
  not like crazed glass. The last second is Lumi's head very large and in profile at the right edge as she passes the
  camera, the tray under the frame line. The plants in the beds are bent by the wind but stand still (they are in the
  plate); only leaves, dust, shards, the pendant and the seedlings move. The meteor that makes the hole is not seen
  (shot 7 shows it from outside).
- **09 seal**: the bay is calm and warm compared with the breach: the red alarm and the flying leaves hardly show
  in this direction (a few leaves and motes cross the frame), so the urgency rests on the cut and the sound. After
  the hatch shuts, Lumi is not seen through the porthole (it is dark glass). About the last 10 frames are the dark empty
  well with two amber strips: right for the story, plain as a picture. The portal's left post is a wide bar in the
  foreground. For this shot the dome's ribs and glass are cut away inside the alcove (`clear_bay`): in the set they
  run through the bay and the pod, which no other shot sees.
- **05 omen**: from 2 s to the cut Lumi's back is to the camera and she moves little (a lean, a slow step back), with
  the streaks small in the sky beyond her; the first streak and her start carry the shot. Her head tips far back, so
  from behind the dark plate at the back of her head shows large.
- **04 tend**: her claws stop a few centimetres short of the seedlings (the arm rig reaches no lower without the
  elbow going through the tray's rim), so the touches read as careful gestures over the tray more than as work; the
  seedling's nod sells it only if you look for it. The hover ring sits right above the tray's far rim.
- **02 window**: the turn at the end is cut by the shot's end before she has left the glass (as the game's shot does).
- Continuity: shot 5 ends and shot 8 begins with Lumi at the table, facing different ways (shots 6 and 7 are between).
  Shot 8 ends where shot 9 picks her up (at the foot of the pod's ramp). The room's lamps are full in 2/4/5 and
  browned out with the red alarm in 8/9. The broken pane is the one the game's `VAULT_HOLE` points at; the space
  helper's shot 7 breaks the dome from outside and was not matched pane for pane.
- Length: 197 f is 8.208 s and 134 f is 5.583 s (the nearest frame to 8.2 s and 5.6 s at 24 fps).
- The film grade is warm; the cool fill from behind is weak, so the calm shots lean amber-brown. The brief's
  "cool sky fill vs warm key" is only partly met indoors.
