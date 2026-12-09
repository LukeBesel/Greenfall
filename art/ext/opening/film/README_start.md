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
| 0.10 to 1.50 s | 2 to 36 | Lumi turns 64 degrees to the bench (in-out with a small wind-up and overshoot). Her head leads the turn by up to 13 degrees and settles after it. Her hover bob dies down by 2.4 s. |
| 0.20 to 2.40 s | 5 to 57 | The glide, 2.2 s, ease in-out cubic: the camera swings from her side to straight behind her and rises to 3.05 m; the rise starts 0.12 s after the swing so the path is an arc. The fov opens from 46 to 70. It ends on the game camera to the number. |
| 2.30 to 3.40 s | 55 to 82 | The letterbox opens over 1.1 s (ease in-out cubic). |
| 2.55 to 3.55 s | 61 to 85 | The amber guide comes up at the bench: a thin soft column of light, no ring, and its light on the bench top. |
| 3.55 to 4.00 s | 85 to 95 | Hold on the first frame of play. |

The end camera is `planet/sphere/sphere_cam.gd`'s follow camera: fov 70 (vertical), distance 6.2, pitch -0.32 rad, focus
1.1 m above Lumi's feet, straight behind her (`game_cam_pose()` in the scene script).

## How it was made

- Scene, light, Lumi and the animation: `art/ext/start/build_start_scene.py` (`--anim s10`; the numbers are `S10_*` and
  `s10_state()`). Lumi is the film model (`art/ext/opening/lumi/build_lumi.py`), the pod is the shared one
  (`art/ext/opening/source/shared/pod.py`).
- Order of work and the commands: `art/ext/opening/source/start/render_s10.sh`.
- Post (letterbox, guide fade, hold, encode): `art/ext/opening/source/start/s10_post.py`. The guide plate:
  `art/ext/opening/source/start/guide_plate.py`.
- Frames are in `/tmp/gf2/start/s10/` (rendered) and `/tmp/gf2/start/s10_final/` (finished), not in git.

Render settings: Cycles CPU, 1 thread, 960x540, 16 samples a pixel, OpenImageDenoise, AgX Medium High Contrast,
exposure -0.35 EV, max 4 bounces (1 diffuse, 2 glossy), persistent data between frames. Under the closed letterbox only
the 2.39:1 band is rendered. Every frame of the glide (0 to 57) is its own render; nothing is interpolated.

**Frame time: about 73 s a frame** on one thread of the shared machine (it was about 120 s while all the helpers were
rendering). That is well over the 20 s the round asked for. The whole yard is in every frame (about 2,500 objects, photo
textures on everything, puddles that really mirror); the cost was cut three ways (the full-frame haze volume replaced by
haze in the shaders, one diffuse bounce, the letterbox crop) and it would take a cut-down set to go further.

## What is a render and what is not

- Frames 0 to 57 are rendered. Frames 1 and 2 are copies of frame 0: nothing moves before 0.10 s except a hover bob of
  under 5 mm.
- From frame 58 the camera is still and nothing in the yard moves, so those frames are the play-camera plate
  (`art/ext/start/renders/v2/play_dusk.jpg`, 1920x1080, scaled down), not 38 more renders of one picture.
- The amber guide is light added to the picture, so its fade is a mix between two plates, guide off and guide on
  (`play_dusk_guide.jpg`; only the part of the frame the guide touches was rendered again).
- The last 4 frames of the glide are mixed into the plate so the landing has no step.
- The letterbox is drawn in post.

## Weak points, honestly

- **The hold is a still.** From 2.4 s nothing moves but the bars and the guide. Lumi does not bob or look up at the
  guide, the pod's smoke does not drift. In the engine these would be alive; here they would have needed 38 more frames.
- **Frame time** (above): 3.5 times the target.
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
