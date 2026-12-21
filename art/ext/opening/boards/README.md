# Opening boards: "Landfall" (57 s)

Storyboard panels, colour script and animatic for the opening in `docs/ext/opening_storyboard.md`. These are
**blocking renders**: simple shapes, the real lenses and camera positions, the value and colour plan. They are not the
final look of any shot (the key art in `../orbit/`, `../harbour/`, `../lumi/` is). Everything was rendered with Cycles on
a CPU and checked by eye and by numbers; nothing here has been seen in the game.

## Files

| File | What it is |
|---|---|
| `s01_black.jpg` ... `s10_handoff_b.jpg` | The panels, 960x540. Shots with a camera move or a cue have an A and a B frame. |
| `storyboard_sheet.jpg` | All 16 panels in a grid with shot id, time range and one line each. |
| `colorscript.jpg` | 3000x420. One strip per shot, widths proportional to duration. A/B shots blend from A to B. |
| `value_check.jpg` | The colour script in greyscale, to read the value plan alone. |
| `animatic.mp4` | The panels timed to the shot list: 57 s, 24 fps, 960x540, no audio. |
| `animatic.gif` | The same at 480 px wide, 8 fps. |

Sources (rebuild everything): `../source/boards/`
- `gf.py`: the blocking kit (scene setup, skies, pod, planet, harbour set, trash, render and post).
- `shots.py`: one function per panel. `python3 shots.py s05` renders one, no argument renders all (about 2 to 3
  minutes each on one core). `GF_SMALL=1` renders 480x270 tests into the scratch dir. `GF_REUSE=1` redoes only the
  post on the last full render.
- `sheet.py`: `storyboard_sheet.jpg`, `colorscript.jpg`, `value_check.jpg`.
- `animatic.py`: `animatic.mp4` and `animatic.gif`.

Reused game assets: `art/models/aurora/aurora.glb` (Lumi, dressed with flat blocking materials and drawn-on eyes),
`art/models/ship/ark.glb` (the ark, same treatment), `art/models/junk/junk_kit.glb` with its albedo (the heaps on the
quay). The pod, the town, the cranes and the planet are procedural blocking shapes.

## Conventions

- **Lens** is a full-frame equivalent. The Blender sensor is fitted vertically at 24 mm, so the panel's vertical field
  of view is the **Godot fov** in the table (`Camera3D.fov`, keep_height): `fov = 2 atan(12 / lens)`.
- **Letterbox**: every panel carries the film's 2.39:1 bars (69 px top and bottom at 540). They are half open in S10 A
  and gone in S10 B, the play view. Compositions were framed inside the bars.
- **Space set** (S2, S3): metres, Z up, planet centre at the origin (S2) or straight below the ark (S3). The planet is
  not to scale; angles are what matter.
- **World set** (S5 to S10): metres, Z up, the landing point is (6, 0), the quay edge runs along +Y at x = 0 with the
  ocean on -X and the town on +X, the workbench is at (16.5, 42). To move a position into Godot's `world` set (origin
  at the landing point, Y up, -Z forward): `godot = (x - 6, z, -y)`.
- **Light on the ground**: one low sun ahead-left over the water (38 degrees left of the quay direction, 8.5 degrees
  up, key `#ffb070`), cool sky fill, the horizon the brightest band.
- **Colour arc**: space cold and near colourless; a warm point on the limb; re-entry the one saturated moment; the
  harbour grey-gold; the cabin dark with two cyan points; the quay warm and wide; the close frame with a thin cyan
  beam; the play view with the single amber guide. Cyan is only ever Lumi; amber is only the guide in S10 B.

## Camera table

| Shot | Time | Lens | Godot fov | Camera (blocking coordinates) | Move across the shot |
|---|---|---|---|---|---|
| S1 BLACK | 0:00-0:04 | none | none | Static. Black, then the star field up to 30% from 2.5 s. | none |
| S2 LIMB | 0:04-0:12 | 135 mm | 10.2 | 3 planet radii from the centre, looking 20 degrees off the centre line so the limb's top sits just below the middle of the frame. Visible sun on the limb, left of centre. Ark 2.5 km from the lens on the limb, right third, nose to the left. | Push in 3% of the distance, ease-out. No roll, no sway. |
| S3 KEEL | 0:12-0:18 | 28 mm | 46 | Under the keel, 2.3 m below it and 20 m aft of the clamp, 3.4 m to starboard. A: pitch -3.5, yaw 8 towards the keel line. B: pitch -19 (the tilt follows the pod for 2 s; pod 9 m below the clamp). | Locked to the ark. Tilt down 15 degrees from 13.5 s, then hold. Sway 0.05. |
| S4 DESCENT | 0:18-0:25 | 24 mm | 53 | Riding with the pod: 12.5 m to its side, 4.2 m above, 2 m behind along its path, aimed 4 m ahead of it. Pod falls 53 degrees below level, shield first. Cloud deck 900 m below. | Drift 6 degrees round the pod (A is -3, B is +3). Dip to warm off-white over the last 0.4 s. |
| S5 HARBOUR | 0:25-0:31 | 50 mm | 27 | Late frame of the push: (-70, -190, 70), over the water, yaw 11 degrees right of the quay line, pitch -8.5. Pod 30 m up on its drogue with the burn lit. The shot starts higher and further out (120 m up, 200 m out). | Slow descending push that tracks the pod. No sway. |
| S6 TOUCHDOWN | 0:31-0:34 | 40 mm | 33 | (11.6, -10.6, 0.6): 12 m from the pod, 0.6 m up, looking 28 degrees left of the quay line, aimed 1.3 m up the pod. | Static. Sway 0.08. |
| S7 EYES | 0:34-0:39 | 65 mm | 21 | Straight on, 4.0 m in front of Lumi, 1.0 m up (eye height), level. A: visor dark. B: eyes on (35.2 s). | Push in 5 cm. |
| S8 FIRST LOOK | 0:39-0:47 | 24 mm | 53 | Lumi at (6, 6) facing +Y. A: 1.6 m behind and 0.5 m to the right of Lumi, lens 1.9 m above the ground, aimed down the quay. B: 8 m behind, 5.2 m up, pitch -13, yaw 3 left. | Crane up and back, ease in-out, top at 43.5 s. |
| S9 FIRST STEPS | 0:47-0:53 | 35 mm | 38 | Side on, looking at the water (-X). A: 4.2 m from Lumi's line, 0.35 m up, aimed a little up at Lumi. B: 3.6 m, 0.42 m up, level, the can and patch right of centre. | Tracks +Y with Lumi, slows, tilts down onto the patch for the last 2 s. |
| S10 HAND-OFF | 0:53-0:57 | 22 to 17 mm | 54 to 70 | A: mid-glide, 2.6 m behind and 2.4 m to Lumi's right, 1.25 m up. B: the game's follow camera (`planet/sphere/sphere_cam.gd`: fov 70, distance 6.2, pitch -0.32 rad), aimed 0.9 m up Lumi, Lumi facing the workbench. | `handoff` glide 2.2 s, inout_cubic. Bars open over 1.1 s. |

## Where the panels differ from the storyboard text, and why

- **S6, horizon**: the text asks for the horizon in the upper third. With a 40 mm lens 12 m from a 3.5 m pod and the
  2.39:1 bars, the whole pod only fits if the horizon sits near the lower third. The panel keeps the whole pod and lets
  it stand against the bright sky. For the upper-third horizon the camera has to go back to about 20 m.
- **S8 B, crane top**: 6 m up and 7 m back puts Lumi below the bottom bar once the horizon is in the upper third. The
  panel uses 5.2 m up and 8 m back, which gives both (Lumi in the lower third, horizon in the upper third).
- **S9 B, the clean patch**: from 0.35 to 0.42 m up, a patch on the ground is seen at a grazing angle and reads as a
  thin bright strip, not a rectangle. It reads because it mirrors the sky against matt grime. If the patch has to
  read as a shape, the last 2 s need the camera at about 1 m with 15 to 20 degrees of tilt.
- **S5**: the panel is a late frame of the push (70 m up), chosen so the horizon band, the cranes against the light and
  the lit burn are in one frame. At the opening position (120 m up, 200 m out) the frame holds no horizon.
- **S2, crescent**: the key light is cheated 15 degrees over the limb so the lit crescent has width while the visible
  sun sits exactly on the limb.
- **S3**: the ark's keel is narrow, so it fills only the top middle of A. A wider belly would frame the shot better.

## Animatic notes

- The title in S2 is a text placeholder in Inter for timing (in 6.0 to 7.5 s, out 10.5 to 11.5 s). The real wordmark
  is `../title/`.
- WREN's two lines are shown as subtitles at 12.6 s and 40.4 s, in English.
- Moves are suggested by a slow scale and by dissolving A into B at the cue times; the dissolve stands in for the
  camera move.
- A small shot label and clock sit in the top bar.
