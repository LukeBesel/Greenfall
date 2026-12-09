# Film shots by the "start" helper (round 2, 9 Dec 2026)

One shot: the last one, where the film gives the game to the player.

| File | Shot | Length | What happens |
|---|---|---|---|
| `s10_handoff.mp4` | S10 HAND-OFF | 4.0 s, 96 frames, 24 fps, 960x540, H.264 yuv420p crf 20 | The camera rises and swings behind Lumi into the game's play camera. The letterbox opens. The one amber guide comes up at the workbench. |
| `s10_handoff.jpg` | poster | | The last frame: the first frame of play, guide lit. |

## The shot, beat by beat

| Time | Frames | Picture |
|---|---|---|
| 0.00 to 0.20 s | 0 to 4 | Low at Lumi's right side (0.8 m up, 3.3 m off, fov 46). She faces the camera side, eyes lit: the shot opens on her face. Dusk, 2.39:1. |
| 0.10 to 1.50 s | 2 to 36 | Lumi turns 64 degrees to the bench (in-out with a small wind-up and overshoot). Her head leads the turn by up to 13 degrees and settles after it. Her hover bob (the game's own, 22 mm) never stops. |
| 0.20 to 2.40 s | 5 to 57 | The glide, 2.2 s, ease in-out cubic: the camera swings from her side to straight behind her and rises to 3.05 m; the rise starts 0.12 s after the swing so the path is an arc. The fov opens from 46 to 70. It ends on the game camera to the number. |
| 2.30 to 3.40 s | 55 to 82 | The letterbox opens over 1.1 s (ease in-out cubic). |
| 2.55 to 3.55 s | 61 to 85 | The amber guide comes up at the bench: a thin soft column of light, no ring, and its light on the bench top. |
| 2.75 to 3.30 s | 66 to 79 | Lumi notices the guide: her head turns 14 degrees to the bench and stays there. |
| 3.55 to 4.00 s | 85 to 95 | Hold on the first frame of play. Lumi still bobs. |

The end camera is `planet/sphere/sphere_cam.gd`'s follow camera: fov 70 (vertical), distance 6.2, pitch -0.32 rad, focus
1.1 m above Lumi's feet, straight behind her (`game_cam_pose()` in the scene script).

## How it was made

- Scene, light, Lumi and the animation: `art/ext/start/build_start_scene.py` (`--anim s10`; the numbers are `S10_*` and
  `s10_state()`). Lumi is the film model (`art/ext/opening/lumi/build_lumi.py`), the pod is the shared one
  (`art/ext/opening/source/shared/pod.py`).
- Order of work and the commands: `art/ext/opening/source/start/render_s10.sh`.
- Post (letterbox, guide fade, Lumi in the hold, encode): `art/ext/opening/source/start/s10_post.py`. The guide plate:
  `art/ext/opening/source/start/guide_plate.py`.
- Frames are in `/tmp/gf2/start/s10/` (the glide), `/tmp/gf2/start/s10_hold/` (Lumi's part of the hold) and
  `/tmp/gf2/start/s10_final/` (finished), not in git.

Render settings: Cycles CPU, 1 thread, 960x540, 16 samples a pixel, OpenImageDenoise, AgX Medium High Contrast,
exposure -0.35 EV, max 4 bounces (1 diffuse, 2 glossy), persistent data between frames. Under the closed letterbox only
the 2.39:1 band is rendered. Every frame of the glide (0 to 57) is its own render; nothing is interpolated.

**Frame time: about 72 s a glide frame** on one thread of the shared machine (65 to 90 s, with the other helpers
rendering), and about 25 s a hold frame (a 308x302 crop). The whole shot is about 1 h 35 min of rendering. That is well over the 20 s the round asked for. The whole yard is in every frame (about 2,500 objects, photo
textures on everything, puddles that really mirror); the cost was cut three ways (the full-frame haze volume replaced by
haze in the shaders, one diffuse bounce, the letterbox crop) and it would take a cut-down set to go further.

## What is a render and what is not

- Frames 0 to 57 (the glide) are each a full render at 960x540. Nothing is interpolated.
- From frame 58 the camera is still, so the background is the play-camera plate
  (`art/ext/start/renders/v2/play_dusk.jpg`, 1920x1080, scaled down). Lumi is not a still: for each of frames 58 to 95
  the part of the frame she touches (16% x 28% of it) was rendered with her bob and head turn, and its difference from
  the same crop in the plate's pose is added to the plate with a feathered edge. Outside that crop nothing moves.
- The amber guide is light added to the picture, so its fade is a mix between two plates, guide off and guide on
  (`play_dusk_guide.jpg`; only the part of the frame the guide touches was rendered again).
- The last 4 frames of the glide are mixed into the plate so the landing has no step.
- The letterbox is drawn in post.

## Weak points, honestly

- **The hold is nearly a still.** From 2.4 s only the bars, the guide and Lumi move (a 22 mm bob and a 14 degree head
  turn, on a figure 6% of the frame high: you have to look for it). The pod's smoke does not drift, nothing blows.
- **The shot opens in shade.** The first second is Lumi in the cool shadow of the square against dim brick; the warm
  light only comes into frame as the camera swings round (from about 1.0 s). It reads as dusk, but the opening frame is
  the dullest of the shot, and a lamp post stands close beside her head in it.
- **A teal shape at the bottom edge** in the first 1.3 s is Lumi's hover ring mirrored in the puddle in front of her,
  cut by the letterbox. It is correct, but it can read as an object on the ground.
- **Resumed after a machine restart.** The frames were rendered in three runs of the same script and numbers
  (14 to 57 and the hold, then 0 and 3 to 13, then 1 and 2). Frame-to-frame change is smooth across the joins
  (measured), but nobody has watched the clip play: there is no player here, it was checked as stills and numbers.
- **Frame time** (above): 3.5 times the round's 20 s target.
- **16 samples**: fine detail in the far town swims a little from frame to frame under the denoiser, most in the first
  second where the background is close and sharp.
- **The glide's last frames against the plate**: the plate is a 20-sample 1080p frame scaled down, so it is cleaner than
  the glide. The 4-frame mix hides the step but the picture does get a touch crisper as it lands.
- **Lumi is small at the end.** That is the game camera. The shot goes from her face filling a third of the band to a
  figure 6% of the frame high.
- **Continuity with S9 is by description, not by file.** S9 (the ground helper's) ends low beside Lumi on the quay by the
  sea; this shot opens low beside Lumi in the start yard (a town square, as in the game's layout). The light is the same
  hour, but the two sets are not the same place. The lead should decide whether S9's set or the game's yard is the truth.
- **The goal card and WREN's line** (storyboard S10) are UI and sound; they are not in the picture.
- No motion blur.
