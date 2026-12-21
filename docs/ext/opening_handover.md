# Opening work: handover (8 Dec 2026)

The owner chose "hand over right now", so the session that started this work stopped it early. This page is everything
the next session needs to carry on: what exists, what each Blender helper was asked to do, and what is left.

## State

| What | Where | Status |
|---|---|---|
| Full storyboard, S1-S10 (57 s): shots, cameras (lens and Godot fov), music sync, sound cues, loading-screen direction, options, how to wire it in | `docs/ext/opening_storyboard.md` | **draft complete**. The asset paths it names are the planned outputs below; most don't exist yet |
| Shared brief for the helpers (rules, palette, tooling, shot list) | `docs/ext/opening_brief.md` | complete |
| Loading-screen concept scene | `ext/opening/loading_concept.{tscn,gd}` | **runs** (`godot --headless --path . res://ext/opening/loading_concept.tscn -- --concept-quit=3`: no errors). Uses **flat placeholder images** in `ext/opening/media/`: replace them with the three loading paintings once they are rendered. Not yet looked at in a rendered run |
| Helper WIP (scripts and early outputs) | `art/ext/opening/wip/<helper>/` | early: see each helper below |
| `art/ext/.gdignore` | | keeps all of `art/ext/` out of Godot's import and the export (`export_filter="all_resources"`) |

Not started: the draft PR "ext: opening storyboard and assets", a README per asset folder, previz clips, the
`ext/opening/README.md`. The later tasks (concept art for planets 2-5, quiet natural sound effects, a trailer storyboard)
were not started.

Tooling notes for a fresh container: `pip install --break-system-packages bpy` gives Blender 5.3.1 as a module (`python3
script.py`). Cycles on CPU works (EEVEE does not run headless). The machine has 4 cores: give each parallel helper
`render.threads` 1-2. Godot 4.7.2 was not installed: the official zip from
`github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip` works (`--version`
prints `4.7.2.stable.official.ed1daf0bf`). Fonts: Inter (OFL) is in `/usr/share/fonts/opentype/inter/`.

## Music timing (greenfall_main.mp3)

The song's loudness was measured in 0.5 s RMS steps from a mono 8 kHz decode. Nobody has listened to it. Entries (the
biggest level steps in the first 70 s): 0.5 s (+11.6 dB), 6.0 (+6.8), 21.5 (+5.8), 29.0 (+4.0), 34.0 (+5.1), 43.0 (+5.4),
46.0 (+3.6), 57.0 (+3.6). It is quiet at about -22 dB to 10 s, swells to -14 dB at 11-16 s, sits at -19 to -21 dB from
20 to 42 s with a dip at 42 s, rises to -15 dB at 43-44 s, and climbs to -12 dB from 68 s. With the song started at film
0:00 these land on: the title (6 s), the pod drop (12-16 s), the cloud break (21.5 s), the retro burn (29 s), the cut to
the cabin (34 s), the top of the reveal crane (43.5 s) and the end of the hand-off (57 s). The full table is in
`docs/ext/opening_storyboard.md` section 3. The `fall_of_lm1.mp3` envelope is flatter (-14 to -17 dB from 16 s to 166 s),
so it is less suited to a short cut.

## Shot list

S1 BLACK 0:00-0:04, S2 LIMB 0:04-0:12 (title 6-11), S3 KEEL 0:12-0:18, S4 DESCENT 0:18-0:25, S5 HARBOUR 0:25-0:31,
S6 TOUCHDOWN 0:31-0:34, S7 EYES 0:34-0:39, S8 FIRST LOOK 0:39-0:47, S9 FIRST STEPS 0:47-0:53, S10 HAND-OFF 0:53-0:57.
Picture, camera, sound and line for each: `docs/ext/opening_storyboard.md` section 4. The brief has a short version of
each.

Note: the brief gives S6 as 0:31-0:35 and S7 as 0:35-0:39. The storyboard moved the cut to the cabin to 0:34, so S7 starts
on the music's entry. **The storyboard wins.**

## The five helpers

All five were Fable agents working in Blender. Each read `docs/ext/opening_brief.md` first. They ran for about 10 minutes
before the handover stopped them. Their scripts write to the output folders named below; on the branch, the scripts
themselves now live in `art/ext/opening/wip/<helper>/`.

### 1. orbit: space shots S2, S3, S4 and the title card
**Outputs planned**: `art/ext/opening/orbit/` (`key_limb.jpg` plus a 3840 version, `key_keel.jpg`, `key_descent.jpg`),
`title/` (`greenfall_wordmark.png` transparent and 2400 wide, `greenfall_wordmark_dark.png`, `title_card.jpg`,
`title_card_sequence.mp4/.gif` 5 s fade), `skybox/space_stars.exr` (4096x2048 half float) plus a preview,
`textures/verdance_albedo.jpg` (4096x2048), `verdance_clouds.png` (4096x2048), `verdance_height.png` (2048x1024),
`verdance_night.png` (optional, very few lights), and `previz/s2_limb`, `s3_keel`, `s4_descent` `.mp4/.gif` (640x360,
24 fps). A README per folder.

**Prompt essentials**:
- Planet: a dead, polluted Earth-like world made procedurally with layered noise and domain warp, not blobby clip-art.
  Grey-brown and ochre land, pale scars of towns on the coasts, dull dark grey-green ocean, small polar caps.
- Clouds: thin, sparse, brownish-grey bands. No blue Earth swirl.
- Stars: a real magnitude distribution with a faint desaturated milky band. No purple or teal nebula, no flares, and no
  seams at the poles or the wrap.
- Key art: a sunrise over the limb, with a small hard sun and a thin amber-brown atmosphere rim. The night side is dark but
  not crushed. The ark (`art/models/ship/ark.glb`) is small and dark with 2-3 warm running lights, placed on a thirds line,
  with lots of negative space for the title.
- Wordmark: Inter Display Medium/SemiBold, all caps, tracking 0.25-0.35 em, `#e9e2d4`. No glow, gradient or bevel.
- Pod: a rounded capsule (warm white `#d9d2c4`, graphite heat shield, one orange band), or a pod from `ship.glb` if one
  exists.
- Descent: a soft orange heat bloom, a thin grey smoke trail, and the cloud deck opening onto a coastline.
- Priorities: textures, stars, limb key art and title first; then keel and descent; then previz.

**WIP on the branch** (`wip/orbit/`):
- `orbit_textures.py` and `orbit_stars.py`.
- `verdance_albedo_4k.jpg`. It is promising: believable continents and a dark ocean, and it reads as a dead world. Next step
  is less smeary warp and sharper coasts.
- `verdance_clouds.png` and `verdance_height.png`, at 1k only. Re-run the script for 4k.
- No star field or key art yet.

### 2. harbour: ground shots S5, S6, S8, S9 and the loading art
**Outputs planned**: `art/ext/opening/harbour/` (`key_first_steps.jpg` plus a 3840 version, the hero key art;
`key_first_look.jpg`), `loading/` (`loading_quay_dusk.jpg`, `loading_pod_night.jpg`, `loading_horizon.jpg`, each
1920x1080 with a quiet lower 25% or side third kept free for the bar; plus `loading_quay_dusk_loop.mp4/.gif/.ogv`, a
seamless 6 s loop with only the water moving), `skybox/dusk_harbour.exr` (2048x1024) plus a preview,
`textures/ground_wet_asphalt_*` and `ground_clean_asphalt_*` (1024 tileable albedo, roughness and normal, checked tiled
3x3), and `previz/s5_harbour`, `s6_touchdown`, `s8_first_look`, `s9_first_steps`.

**Prompt essentials**:
- One scene script, `harbour_scene.py`.
- The quay: curved stone and concrete, wet dark asphalt `#55453d`, and puddles that mirror the sky.
- The water: the ocean to one side (grey-green, a gentle swell) with a breakwater, pilings and a buoy.
- The town: low brick and stone, 2-5 floors with real window recesses and a few lit warm windows, fading into warm haze.
  Two cranes in silhouette.
- Trash: nameable heaps from `junk_kit.glb` and the Poly Haven CC0 props, at real scale and sunk slightly into the ground.
- Props: a teal workbench far off, the landed pod with an open hatch and a warm interior, and Lumi from
  `art/models/aurora/aurora.glb` (the only cyan).
- Light: sun 5-10° up, key `#ffb070`, shade `#4a5a78`, light volumetric haze.
- No lake in the town centre.
- The hero frame: low and close; Lumi lifts a crushed can with a thin cyan beam, with a strip of visibly cleaner, darker,
  wetter asphalt behind.
- Priorities: the two key arts, the loading art and the sky first; then the textures; then previz.

**WIP on the branch** (`wip/harbour/`):
- `harbour_sky.py`.
- Dawn, dusk and night sky previews (JPG). The EXRs are not kept; the script remakes them. The dusk sky is good: a warm
  horizon, a cool zenith, soft cloud.
- The scene itself was not built yet.

### 3. start: the starting scene as the player first sees it
**Outputs planned**: `art/ext/start/` (`play_dusk.jpg`, `play_morning.jpg`, `play_night.jpg` from the game's play camera,
which sits 6-7 m behind Lumi and 3-4 m up at about fov 50; `clean_before.jpg`, `clean_after.jpg`,
`clean_before_after.gif`; `layout_topdown.png` labelled in Inter; `current/` with 3 of today's frames at 960 wide for
comparison; README), plus `docs/ext/start_scene_design.md`.

**Prompt essentials**:
- Match `world_target.jpg` and `lumi_concept.png`, minus the purple beam and ring, the bunting and the rainbow flowers.
- Take today's frames from `origin/art/direction:docs/art/review/base/play_yard_*.jpg`.
- Respect the real layout: `data/start_area.json`, `planet/sites/yard_site.gd`, `systems/camp/yard_art.gd`.
- The design doc covers: the first impression; target-vs-today differences, worst first, each with its owning track and
  file (A1, A2, A3, A4, A5, A8 in `docs/HELPERS.md`); a light rig table with Godot numbers per time of day; a material
  table; and a do-not list. Under about 250 lines.

**WIP on the branch** (`wip/start/`):
- `gen_maps.py` and `layout.py`.
- Ground maps: `cracks.png`, `paint.png` and `clean.png`. A large `scraps.png` (8.9 MB) was left out; `gen_maps.py`
  remakes it.
- No renders yet.

### 4. lumi: lookdev to the concept, and shot S7
**Outputs planned**: `art/ext/opening/lumi/` (`lookdev_turnaround.jpg` 2400x800 in 5 views, `lumi_dusk_portrait.jpg`,
`s7_eyes.jpg` plus `s7_eyes.mp4/.gif` for the 4 s eyes-open in the dark cabin, `material_values.md` with Godot
StandardMaterial3D values per part, README listing the differences between the model and the concept for track A1).

**Prompt essentials**:
- Re-shade `aurora.glb` in Blender without changing the file.
- Shell: warm off-white with wear that is chipped edges, grime climbing from below and micro-scratches, not uniform speckle.
- Visor: glossy black that reflects the environment, with restrained emissive cyan crescent eyes (no bloom halos).
- Graphite joints and the small orange accents.

**WIP on the branch** (`wip/lumi/`):
- `lumi_common.py` and `turnaround.py`.
- `turnaround_test.png`: 5 views on warm grey. It is already close to the concept's turnaround row. The eyes read as round
  rings rather than crescents, so check the concept.

### 5. boards: storyboard panels and colour script
**Outputs planned**: `art/ext/opening/boards/`:
- `s01_black.jpg` ... `s10_handoff.jpg` at 960x540, with A/B frames for moving shots.
- `storyboard_sheet.jpg`: captioned in Inter, graphite on warm off-white.
- `animatic.mp4/.gif`: timed to the shot list.
- `colorscript.jpg`: 3000x420, strip widths proportional to duration. The arc runs cold space, warm limb, hot re-entry
  (the only saturated moment), grey-gold harbour, the dark cabin with two cyan points, the warm wide quay, the close frame
  with a small cyan beam, then the play view.
- `value_check.jpg`, and a README with a camera table per shot.

**WIP on the branch** (`wip/boards/`): `gf.py`, the blocking-scene library. No panels yet.

## Next steps, in order
1. Re-run the helpers from their prompts above. Start from `docs/ext/opening_brief.md` and the WIP scripts, and point the
   outputs at the final folders.
2. Replace the placeholders in `ext/opening/media/` with the three loading paintings and render the concept (xvfb,
   `--concept-frames=DIR`). Look at it, then write `ext/opening/README.md`.
3. Check that every path the storyboard names exists, and update any that don't.
4. Open the draft PR "ext: opening storyboard and assets" into `claude/kind-wright-rhxixd`, with images and GIFs and the
   wiring notes from storyboard section 7. Never push to `claude/*` or `main`.
