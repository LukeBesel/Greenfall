# Track A1 art-lumi: hand-off at the pause of 9 Dec 2026

For a model that has never seen this session. Branch `art/lumi`. Everything up to `946857e7` is tested and already
handed to the integrator; the commit after it is **WIP** (see "Half done"). Owner files: `player/patch_model.gd`,
`player/lumi_style_rig.gd`, `art/models/aurora/**`, `tools/hero/**`, `scenes/hero_preview.*`, robot visuals
(`robots/robot_visual.gd` drawing code only, `art/models/robots/**`), `docs/archive/HANDOVER_AURORA.md` (the long notes:
read its three "Track A1" sections first). Rules: `docs/archive/HELPERS.md`, look: `docs/ART_DIRECTION.md` (branch art/direction).
All renders here are software GL, Low, 960x540: nothing is evidence about a real GPU.

## Done and tested
Full `tools/run_tests.sh` on `946857e7` (= origin/wt/batch5 of 9 Dec 05:44 UTC + this track): exit 0, GUT 1741/1741,
every check_exit step PASS. Art guard last run on `b51e5dd`: Lumi's lines pass; its 3 FAILs were not this track's
(new Skimmer triangles, the known 1424/1426 target variance, load time under a loaded machine, not A/B-tested).
- **Lumi's look** (stage 1, merged as PR #28): paint as used metal (`art/shaders/hero_paint.gdshader`: tone drift `stain`,
  dirt under seams / undersides / low on each part, rare lone chips), heavier arms with a dark core, the concept's antenna
  blade on a sprung hinge, one-ring hover unit, 13 mm seams, dark lower hull, `LM-1` stencil and an orange band on the
  back of the helmet, contact shadow + hover-light pool placed by a ray (`_update_ground`), motion with weight.
- **Budget** (stage 2): Lumi at the play camera is 76 surfaces, 38 shadow casters, 97,878 triangles (budget 85 / 64 / 150k).
  `tests/test_hero_model.gd`: `test_draw_budget`, `test_merged_parts_keep_their_materials`, `test_held_holo_shows_on_lumi`.
- **Art review 2**: shell paint capped at saturation 0.45 on the planet (`PatchModel.shell_color`; also two lines in
  `systems/lumi_style.gd` `_recolor`, outside this track); band chips at its edges and is a third narrower; holo screen
  (Locker "held: holo") larger, out past his right shoulder.
- **Night**: hover light 0.9 over 3.4 m, a little ahead of him. Board `docs/art/lumi_a1_night.jpg`. On the wet pad from
  the play camera the pool is still modest.
- **Workers, look unchanged** (the owner's robot-faces thread set it): shadow casters 11-25 -> 4-9 each, triangles
  12-15k -> 8.5-10.5k, a wheel is one draw (`art/shaders/worker_wheel.gdshader`), surfaces 36-52 -> 29-45.
  `tests/test_worker_visual.gd` `test_near_draw_budget` is a ratchet (`NEAR_CEILING`); the perf track's target is
  12 meshes / 16 surfaces / 6 casters / 8k triangles (`NEAR_BUDGET`): not reached.
- **Settler livery** for the owner to compare, OFF: `RobotVisual.SETTLER_LIVERY` (false) / dev flag `--worker-livery`.
  Board `docs/art/workers_livery_choice.jpg`.
Boards in `docs/art/`: lumi_a1_stage1.jpg, lumi_a1_locker.jpg, lumi_a1_motion.jpg, lumi_a1_stage2.jpg,
lumi_a1_night.jpg, workers_a1_stage1.jpg, workers_livery_choice.jpg.

## Half done (the WIP commit on top of 946857e7)
It compiles; `test_hero_model` 19/19, `test_worker_visual` 6/6, `test_planet_robots` 18/18 pass on it. NOT run: the
full suite. Rendered (`screenshots/a1/s9`, not in git) but the frames were **never looked at**: the pause came first.
1. `player/patch_model.gd` `_build`: Lumi's two helper lights (key, fill; they lit only his own meshes) are removed and
   the beacon's light is visible only while the detector signals (`set_beacon`), so he carries ONE omni (perf track's
   light budget). Unknown: how much darker he reads at dusk and night without the helpers. If too dark: raise
   `rim_strength` in `_paint` or bring ONE helper back and say so to the perf track (G5).
2. `robots/robot_visual.gd` `_build_worker`: a soft dark contact patch under each worker (node "contact", a child of
   `_ground`, placed by the same ray in `_slow_tick`), agreed with the integrator, +1 draw each. `NEAR_CEILING` raised
   to 42 meshes / 46 surfaces for it. Unknown: whether it shows, is too strong by day, or z-fights the glow plane.
To judge both: `tools/hero/stage_render.sh OUT play workers`, then `tools/hero/play_sheet.py OUT x.jpg --crop` and
compare with the same from a checkout of `946857e7`.

## Not verified
- Anything on a real GPU, Forward+ / Metal, High preset, 60 fps.
- The thinned workers at work in the globe beyond 30 px size; Mk III / IV and the job kits only in the studio line-up.
- Motion: judged in the studio harness `tools/hero/anim.tscn` (it makes Patch's calls), not in a globe run; later
  owner threads (game/lumi-motion, game/lumi-idle) changed motion after it and I did not re-judge.
- The film shots and the title screen since stage 1.
- The guard's load-time FAIL (55 s vs 33 s) was never A/B-tested against the base.

## Next three steps
1. Look at the WIP frames (above); keep, tune or revert the one-light change and the contact patch; full suite; hand off.
2. Worker surfaces toward 16: the hover looks' pods (2 surfaces + a glow each: mark the cap in vertex colours as the
   wheel does), then merge the lamp / ring / status / beacon meshes and the face pieces that never move apart
   (`PlanetRobots.face` is the robot-faces thread's code: merge only, no look change; tell G11 first).
3. Lumi against the concept (owner wants it exact; `art/concept/lumi_concept.png`): the head is rounder than the
   concept's wide flat helmet (moving it moves visor, ears, `ACC_FIT`, face shader measures); eyes are thin rings where
   the portrait has thick crescents (face shader `art/shaders/bot_face.gdshader`, owner's call first).

## Commands
```
blender -b --python art/models/aurora/build_aurora.py && python3 tools/hero/bake_masks.py   # Lumi's model, then ALWAYS the masks
blender -b --python art/models/robots/build_workers.py                                    # workers.glb
godot --headless --import --path .
SKIP_ROUNDTRIP=1 tools/run_tests.sh -gselect=test_hero_model      # also test_worker_visual, test_lumi_style, test_planet_robots
tools/hero/stage_render.sh OUT [studio designs play scoop workers film title]   # PLAY_ARGS="--lumi-set=held:holo", WORKERS="scoopie:2,haulbug:2 --worker-livery"
tools/hero/stage_board.py OUT.jpg DIR [DIR2] [--locker]; tools/hero/play_sheet.py DIR OUT.jpg --crop
godot --headless --path . -- --fresh --orbit --no-intro --robots=scoopie:8,haulbug:6,drip:4,seedling:4,multibot:4 --scene-stats=40 --quit-after=45
tools/run_tests.sh            # full, about 35 min; ART_GUARD_RENDER=1 tools/art_guard.sh
```
Renders: one at a time; start long ones detached (`nohup setsid ...`), the container restarted three times in this session.
`screenshots/a1/` and `screenshots/art_guard/` are in `.git/info/exclude` here (bulk frames stay out of git).

## Rulings and open questions I worked under
- Owner, 8 Dec: looks and feel first, one planet, calm clean-up mood, professional, not "made by AI".
- Cyan is Lumi's only; workers' running lamps amber; no green lamps (art direction 4).
- **Workers' paint: the owner's own thread's look stands** (role colours, family face, coral Skimmer). The Settler
  livery board is with the owner as a question; do not turn `SETTLER_LIVERY` on without his answer. My reading sent with
  it: the livery ties them to Lumi but a white worker is harder to find in white litter.
- Do not redo the robot-faces faces. Tell G11 (robot logic) before structural changes in `robots/robot_visual.gd`.
- Light budget (perf track): Lumi 1 unshadowed omni, always; range 9 m or less.
- Open: head shape and eye style against the concept (owner's call); whether the hub colour may be folded further.
