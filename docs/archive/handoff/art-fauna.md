# Hand-off: track A6 art-fauna (paused 9 Dec)

Branch `art/fauna`, draft PR #20. Head at the pause: the commit that adds this file, one above `fe2de257`
(= `wt/batch5` merged on 9 Dec + this track). The tree compiles and imports with no errors.
Notes with the full history of what was looked at: `docs/art/FAUNA.md`. Brief: `docs/archive/HELPERS.md`, the art
direction on branch `art/direction` (`docs/ART_DIRECTION.md`, `docs/art/review/FINDINGS_0N.md`).

## Done and tested
- Every shader-rigged animal drew black on the Compatibility renderer (a MultiMesh with custom data and no
  instance colours gets `COLOR = 0` in Godot 4.7): `Fauna._batch` sets `use_colors`, `_flush_batches` writes white.
  The same may hit `plants/meadow.gd` and the ivy cards (not this track's files; reported to the main session).
- Cat, roe deer (doe, buck) and red fox rebuilt in Blender (`art/models/fauna/build_quad.py` -> `cat.glb`,
  `deer.glb`, `stag.glb`, `fox.glb`, `gaits.json`): one skin of 7-8 thousand triangles, gaits keyed on the feet
  and played at ground speed (`FaunaRig.gait_speed`, `Fauna._drive_rig`), no fur shells.
- Small animals (`build_small.py` -> `*_parts.glb`, `fauna/fauna_models.gd`): rabbit rebuilt crouched, frog, robin,
  pigeon (0.82 size, upright), mallard, fish (0.62 size, 7 cm deeper) recoloured; `art/shaders/fauna.gdshader`
  `coat_sat` 0.55.
- A walking animal stops in front of a thin prop (`Fauna._step`).
- Dev tour: `tools/fauna_tour.sh OUTDIR` (`fauna/fauna_tour.gd`), `tools/fauna_sheet.py`, `tools/fauna_gait_probe.gd`.
- Tests: `tests/test_fauna_rig.gd` (4), `tests/test_fauna_space.gd` (13), `tests/test_fauna.gd` (10): 27 pass on
  `fe2de257`.
- Full `tools/run_tests.sh` + `ART_GUARD_RENDER=1 tools/art_guard.sh` last FINISHED on `40203af` (batch 5 of that
  hour): 1703 of 1706 unit tests pass; the 3 failing (test_bloom_closed_release, test_end_card_overlay) and the
  failed checks walk_travel, walk_travel_all, walk_input, beam_audit are the integrator's known reds on the base,
  none in fauna. Art guard: FAIL "animations gone" on deer/fox/stag and WARN "materials gone" on the cat are meant
  (see below); FAIL builder robot/skimmer/salvage and FAIL targets are not this track's.

## Not verified
- NO full run finished on the four commits after `40203af` (rabbit rebuild, shader `coat_sat`, cat face, frog,
  pigeon, `_leave` hold): the run on `fe2de257` was stopped at the pause, about a third in, nothing red so far.
  Only the three fauna test files were run on them.
- Everything was rendered with software GL, Low, 960x540: nothing here is evidence about a real Mac GPU, and
  the cost of four skinned 8 k-triangle rigs on a Mac was not measured.
- Heron take-off, birds in flight, bees, fireflies and night at play distance were not judged.

## Half done / open, worst first
1. A bird's first take-off frames use the flat flight mesh at ground level (`Fauna._model_for`: `_fly` as soon as
   the state is FLY / LEAVE). Wants a rearing-up frame or the standing mesh until it is a wing-beat off the ground.
2. Fish by day read as pale ovals under the surface (`fauna.gdshader` seen through the water); bees are 6 cm
   striped pills (`fauna_models.gd`).
3. A walking pigeon sank to its belly on painted hatch markings (ground height vs. the prop; not looked into).
4. Animals further than 30 m from Lumi can stand in props: the prop grid (`Fauna._ensure_space`) only covers 30 m
   round him; they move out a second or two after he comes near.
5. Arrival as land gets clean and calm behaviour were NOT touched: the owner's thread on branch `game/wildlife`
   (PR 68, stacked on this branch) owns spawning, new species and first-return beats. Merge it, do not redo it.
6. Art director's rule not yet enforced anywhere: few and still ("one animal in view is an event; five is a zoo").
   Counts are `per_hex` / `cap` in `data/fauna.json`.

## Next three steps
1. Merge the newest batch / main line, run the full `tools/run_tests.sh` and `ART_GUARD_RENDER=1 tools/art_guard.sh`,
   send the hand-off for the four unverified commits.
2. Fix item 1 (take-off), render `LIST=heron:walk,pigeon:walk BURST=12 tools/fauna_tour.sh DIR`, look at the burst.
3. Read the art director's next FINDINGS on `art/direction` and answer its A6 section with new boards.

## Commands
- Boards: `CLEAN=7,5 TIMES=0.5,0.735 BURST=0 START=150 LIST="cat,cat:sit,cat:sleep,cat:walk,rabbit,frog,pigeon,duck,fox,deer,heron,songbird" tools/fauna_tour.sh screenshots/a6/x`
  then `python3 tools/fauna_sheet.py OUT.jpg 6 screenshots/a6/x/t_*_close.png`. One model alone:
  `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 640x480 res://tools/fauna_lineup.tscn -- --models=rabbit,rig:cat:Sit:0 --out=PREFIX`.
- Rebuild models: `blender -b --python art/models/fauna/build_quad.py -- --only=cat` and
  `blender -b --python art/models/fauna/build_small.py -- --only=rabbit`, then `godot --headless --import --path .`.
- Tests: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gselect=test_fauna_rig.gd -gexit`.

## Rulings worked under
- Art direction: cyan is Lumi's only, green is for plants (olive, never lime), animal coats muted naturals with
  saturation under 0.5, darker back and lighter belly, matt; eyes may be the one accent. The game's look adds
  saturation (env.adjustment_saturation 1.2), so author lower than it should read.
- Trimmed on purpose, safe to re-record in the art baseline: the vendor clips on deer / stag / fox (Attack*, Death,
  Gallop_Jump, Idle_2, Idle_Headlow, HitReact*, Jump_toIdle) and the cat's Mouth / Nose / Whisker materials. No code
  or data names them (grep over fauna, data, tools, tests, and `origin/game/wildlife`).
- Sounds belong to track G6; what each animal needs is listed at the end of `docs/art/FAUNA.md`.
- Files touched outside `fauna/**` and `art/models/fauna/**`: `art/shaders/fauna.gdshader`, `fauna_fur.gdshader`,
  `fauna_eye.gdshader`, `data/fauna.json` (coat colours, fish and pigeon scale), `tools/fauna_lineup.gd`,
  `tools/fauna_tour.sh`, `tools/fauna_sheet.py`, `tools/fauna_gait_probe.gd`, `tests/test_fauna_rig.gd`,
  `tests/test_fauna_space.gd`, `docs/art/**`.
