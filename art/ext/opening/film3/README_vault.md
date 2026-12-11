# film3: the vault shots (2, 4, 5, 8, 9), round 3

Made by the "vault" helper on 9-10 Dec 2026 for `docs/ext/opening_round3.md`: the inside of the ark's garden dome (the
seed vault), from the calm before the storm to Lumi leaving in the pod with the tray. Every clip is 960x540, 24 fps,
H.264 yuv420p crf 20, the shot table's length to the nearest frame; no letterbox, no subtitles. No frame is
interpolated. Nobody has watched the clips play or heard them with the music: they were judged as stills and contact
sheets (first, middle and last frames of every shot, and more round each action).

| File | Length | What happens |
|---|---|---|
| `02_window.mp4` | 6.5 s, 156 f | Lumi at the curved glass, one claw against it, looking out at brown Verdance; at 3.2 s her head and arm sink; at 4.7 s she turns away, head first, toward the planter table. Slow push in. |
| `04_tend.mp4` | 8.2 s, 197 f | (Polish pass, 11 Dec.) Three-quarter side view at tray height: Lumi hovers at the end of the seedling tray (it stands on two empty trays on the planter table), the beds and the dome's ribs behind, the planet's rim soft on the right. Her body holds still (one small lean, a slow hover drift). Her eyes are down on her right claw, which does three things once each, with a pause between: it takes a crooked seedling at the tray's corner and sets it upright (0-2.3 s, the seedling settles when she lets go), firms the soil at its foot (2.9-4.1 s), and touches a leaf of the big seedling beside it, which gives and swings back (4.4-5.6 s). From about 5.2 s, over "And you have kept the last plants alive", her eyes lift first, then she straightens and turns her head to look out through the glass toward the planet, and her claw comes to rest on the tray's corner. Slow push in. |
| `05_omen.mp4` | 5.5 s, 132 f | Low and wide under the dome, Lumi at the tray facing us. From 0.5 s a bright streak crosses the glass from upper left to right and its light sweeps the room; at 0.7 s she starts, head up, and turns round to the glass (done by 2.0 s), leaning back to look up. Three more streaks from 2.6 s, further off; she backs away from the glass a little. Her back and one ear ring are toward us from 2 s on. |
| `08_breach.mp4` | 5.6 s, 134 f | The same room in the alarm: red beacons swelling, the lamps browned out. A pane high on the right is holed at the cut, cracks run out across it in jerks, it gives at 1.05 s and its shards go out; leaves and dust stream across the room to the hole all through, the plants lie over. Lumi flinches and looks at the hole, then at the tray; takes it at 1.8 s, lifts it, and from 2.5 s flies with it round the table and out past the camera, close, toward the pod. |
| `09_seal.mp4` | 5.5 s, 132 f | (Polish pass, 11 Dec: retimed.) Through the bay's portal, the pod on its lift with the hatch down as a ramp. Lumi comes in fast from the right with the tray and is inside by 0.8 s, turns to face the room she is leaving (her face and the seedlings in the doorway, 1.0-1.4 s); the hatch swings up from 1.4 s and bangs shut at about 2.05 s (a small bounce, a shake). At 2.08 s the lift lets go with a clunk and the pod sinks at once, faster and faster, the posts' amber strips blinking and the shaft's strips coming up; it is gone into the floor by about 4.5 s. The last second is the empty well with its amber strips, a red alarm beacon swelling on the bay's walls and leaves blowing across the bay's mouth toward the breach. |

Poster `.jpg`: frame 70 (window), 120 (tend: the claw on the leaf), 40 (omen), 40 (breach), 30 (seal: Lumi in the doorway).

## Polish pass, 11 Dec 2026 (04 tend, 09 seal)

The owner watched the film: "much better", but in the tending shot Lumi "kind of just humps the plants when looking
at them", and "there was a weird pause before switching to when he goes into the escape pod". This pass re-staged 04
and retimed 09; 02, 05 and 08 are unchanged. This time the motion was judged on contact sheets of every 6th (and
round the actions every 3rd) frame of the clips and frame-to-frame difference numbers, not only on stills; still
nobody has watched them play with the music.

- **04**: the old shot pitched her whole body at the tray and back again and again; now the body holds one small lean
  and a slow hover drift (no pitch-and-return), and the arms do the work, solved per key pose (`reach`, `tend_solve`,
  cached in `/tmp/gf3/vault/tend/ik_keys_v2.json`) and eased from key to key with holds (`tend_track`, timings in
  `TEND_T`). New camera (side, three-quarter, tray height), new plate.
- **09**: `SEAL_T`: in by 0.8 s, hatch shut ~2.05 s, lift lets go at 2.08 s (clunk, then sinking at once:
  `drop = 3.5 (0.35 k + 0.65 k^2)` over 3 s), gone by ~4.5 s. `Gust` (a few analytic leaves across the bay's mouth),
  a red `BayAlarm` light on the bay (FG pass only), the room's red plate at `SEAL_RED` = 2.2x, the posts' amber
  strips blinking while the lift runs. The old plates were reused (same camera).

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
| tend | 6 min | 33 s (20 s when the machine was quiet); polish pass: 20 s |
| omen | 5.5 min (three light plates) | 15 s |
| breach | 10 min | 23 s (13-50 s) |
| seal | 5 min | 45-60 s (full frame, the pod and the whole bay live); run as two processes over two frame ranges; polish pass: 42 s (plates reused) |

## Honest weak points

- **Nobody has seen them move.** All judging was on stills. The fast parts (the breach's leaves, Lumi's dash past the
  camera, the hatch) may read differently in motion.
- **08 breach**: the cracks are a Voronoi net of white lines; on a still they look a little drawn, like a graphic,
  not like crazed glass. The last second is Lumi's head very large and in profile at the right edge as she passes the
  camera, the tray under the frame line. The plants in the beds are bent by the wind but stand still (they are in the
  plate); only leaves, dust, shards, the pendant and the seedlings move. The meteor that makes the hole is not seen
  (shot 7 shows it from outside).
- **09 seal**: after the hatch shuts, Lumi is not seen through the porthole (it is dark glass). The last second
  (about 4.5-5.5 s) is the empty well: amber strips, the red beacon swelling, leaves crossing; better than a dead
  hold, but still the plainest picture in the shot. The red is a light on the bay itself plus the room's red plate at
  2.2x; it reads as an alarm on the walls and pillars, not as a strobe. The portal's left post is a wide bar in the
  foreground. For this shot the dome's ribs and glass are cut away inside the alcove (`clear_bay`): in the set they
  run through the bay and the pod, which no other shot sees.
- **The cut 08 -> 09**: the owner's "weird pause before switching to when he goes into the escape pod" may also be
  the end of `08_breach`: its last ~0.8 s (from about frame 114) is Lumi's head large at the right edge, drifting
  only a little, before the cut. 09 now opens with Lumi already moving fast up the ramp, which helps, but 08 itself
  was not changed in this pass (outside this pass's files). If the pause is still felt, trimming 08's tail in the cut
  (and letting 09 start a few frames earlier) would need the music timing rechecked.
- **05 omen**: from 2 s to the cut Lumi's back is to the camera and she moves little (a lean, a slow step back), with
  the streaks small in the sky beyond her; the first streak and her start carry the shot. Her head tips far back, so
  from behind the dark plate at the back of her head shows large.
- **04 tend** (polish pass): Lumi's arms are short for the low planter table (shoulders at 0.84 m, soil at 0.53 m:
  about 10 cm out of reach from any place her body fits), so in this shot the tray stands on two empty trays, 12 cm
  up. In shots 2, 5 and 8 the tray lies on the table: a continuity cheat between 4 and 5 (the streak and the new
  angle should hide it). For the same reason she works at the tray's end, not on the window side where shots 5 and 8
  have her: she is about 0.5 m from where shot 5 opens. Her claws do reach the plants now (each key pose is solved
  so a claw tip is on the seedling, within 2 cm), but the hands are small in the frame and her big visor is above
  them; at 960x540 the straightening and the soil press read, the leaf touch is the clearest. Her left claw hovers
  near the tray's far rim (it cannot reach it). Her pupils are moved for this shot (down and to her right while she
  works, up when she looks out): a new eye image from `eye_image_gaze`, same drawing as `build_lumi.eye_image`.
  The planet is only a soft rim at the right edge from this angle; her last look is off-frame right, toward it.
- **02 window**: the turn at the end is cut by the shot's end before she has left the glass (as the game's shot does).
- Continuity: shot 5 ends and shot 8 begins with Lumi at the table, facing different ways (shots 6 and 7 are between).
  Shot 4 (polish) ends with Lumi at the tray's end looking out; shot 5 opens with her at the window side of the
  table facing the room.
  Shot 8 ends where shot 9 picks her up (at the foot of the pod's ramp). The room's lamps are full in 2/4/5 and
  browned out with the red alarm in 8/9. The broken pane is the one the game's `VAULT_HOLE` points at; the space
  helper's shot 7 breaks the dome from outside and was not matched pane for pane.
- Length: 197 f is 8.208 s and 134 f is 5.583 s (the nearest frame to 8.2 s and 5.6 s at 24 fps).
- The film grade is warm; the cool fill from behind is weak, so the calm shots lean amber-brown. The brief's
  "cool sky fill vs warm key" is only partly met indoors.
