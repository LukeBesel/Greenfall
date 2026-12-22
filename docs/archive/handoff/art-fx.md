# Hand-off: track A5 art-fx (effects and the feel of the clean-up job), paused 9 Dec 2026

For a model that has not seen the session. Read first: `docs/archive/HELPERS.md` (rules, track A5), `docs/ART_DIRECTION.md`
(on `origin/art/direction`; sections 4 and 8 bind this track), `docs/art/FX.md` (what was found and changed in stage 1).

## Branch and state
- Branch `art/fx`, draft PR #30 (not for merging there; the integrator merges tracks). Head: see `git log -1` (this file is its last commit).
- Contains `origin/wt/batch5` at bd8e39c merged in. The tree compiles (`godot --headless --import --path .` prints no SCRIPT ERROR).
- Hand-off 1 (sha 190631f) is already in the integrator's batch. Everything after it is NOT merged by the integrator yet.

## Done and tested
- Full `tools/run_tests.sh` on b6b02a0 (the merge of bd8e39c): GUT 1736 passed, 0 failed; check_exit 39 PASS, 1 FAIL.
  - PASS includes `fx_walk`, `guide`, `beam_audit`.
  - FAIL: `walk_travel`, "Lumi carries a bale to sell (0)". On `origin/wt/batch5` alone that walk PASSES. Rerun alone on
    `art/fx` the same step passed ("(1)"), but the run was stopped by the pause before it finished. So: fails 1 of 2 on
    this branch, cause not found. NOT RESOLVED. Suspects, mine: `automation/depot.gd` `_swallow` (the sale tween is now
    0.54 s, was 0.40 s), `player/pickup_fx.gd`; not mine: G9's sweep in `player/patch.gd`. It ran 4 walks at a time.
- Stage 1 (in the batch): physical pickup (`player/pickup_fx.gd`), clean-trail mask (`art/clean_trail.gd` +
  `planet/sphere/sphere_ground.gdshader` uniforms `trail_*`, `reveal_*`), quiet hex finish (`FeelFx.hex_done`), bale press
  and sale with weight, `art/fx_palette.gd`, every sparkle/confetti burst drawn as a dust puff (`Vfx.CALMED`), thin rings.
- Since then, on this branch: `CleanTrail.sweep(from, to, half_width, took)` with a 0.2 s lag (called by G9's
  `player/patch.gd` on `game/feel`); no camera shake from the press, the sale or a big piece; no floating STREAK text or
  ring (`systems/events.gd`); the goal hex outline stands 0.22 m over a static hit and has a 0.5 m amber band
  (`story/objective_hex.gd` `_surface`, `PAD_LIFT_M`, `CURTAIN_M`); the guide (`story/waypoint.gd`) is on one constant
  `FxPalette.GUIDE`, mix-blended, no white core, fades within 30 m of Lumi, thin ring, `BEAM_H` 45, `BEAM_W` 1.3.

## Rendered and looked at (software GL, Low, 960x540; nothing about a real GPU)
- `docs/art/fx_hexline_day_dusk_night.jpg`: the goal hex outline on the start pad reads at day, dusk, night from 18 m and
  11 m. From 31 m it is behind the yard sign in those frames: not confirmed at that distance.
- `docs/art/fx_scene_before_after.jpg`, `fx_hex_before_after.jpg`, `fx_pickup_before_after.jpg` (stage 1).

## Not verified
- The guide beam at `BEAM_H` 45 / `BEAM_W` 1.3 has not been seen in any frame. The last guide frames (28 m high, 0.9 wide):
  arrows read day/dusk/night; the beam was a thin line, clear at night, barely readable by day.
- The clean trail and the hex wipe have never been SEEN in a render (the start town is paved and littered; paving and
  litter shaders do not read the mask). Checked by numbers only (`--fx-walk`).
- The sale at the bin was never rendered. `tools/fx_burst.gd` `_sell` staging was changed to walk to
  `Objectives.bin_point` but not rerun.
- `ART_GUARD_RENDER=1 tools/art_guard.sh` and `--hitch` were never run on this branch. `docs/archive/ROADMAP.md` has no entry.
- `tools/fx_burst.gd` `guide` capture produced no frames when run after `hexline` (at the "hex" goal step); not looked into.

## Rulings in force
- Cyan is Lumi's alone, including her scoop beam (ART_DIRECTION 4). Amber `#ffb342` = next step (the hex outline).
- `FxPalette.GUIDE` stays violet `(0.74, 0.48, 1.0)` until the owner answers amber vs violet; one line to flip.
- `BEAM_H` must be 40 or more (`tests/test_v1guide_guidance.gd`); lower needs a frame from 150 m with buildings between.
- G12 owns the logic of `story/waypoint.gd` and `ui/edge_arrow.gd`; this track owns their look. Tell G12 what changes.
- Never loosen a test; fix causes.

## Open asks not started
- Art director's review 4, item 5 (`docs/art/review/FINDINGS_04.md` on `origin/art/direction`): the guide reads as debug
  markers. Wanted: ring as a soft ground glow, chevrons with a little thickness and a faint light (or replaced by the
  trail), beam soft and never a hard column; frames at the workbench step, day/dusk/night, before/after.
- A0's question: a cyan line from Lumi down the pad to the screen edge in `play_yard_dusk/night`. Not traced. It is not
  drawn by `pickup_fx.gd`, `clean_trail.gd` or `vfx.gd` as far as read; unconfirmed.
- G9 will send look-back frames of the swept strip (3 m, 12 m, day and night) to judge: one unbroken band, soft edge.
- `art/feel_fx.gd`: the node half (first robot rollout, upgrade show-off) is never created on the globe: wire or delete.

## Next three steps
1. Settle `walk_travel`: `tools/check_exit.sh --only=walk_travel` three times on this branch; if it fails, read
   `screenshots/check_exit_walk_travel.log` round "carries a bale to sell" and compare with `origin/wt/batch5`.
2. Render the guide at the workbench step, day/dusk/night, and do review 4 item 5 in `story/waypoint.gd` (look only).
3. Full `tools/run_tests.sh`, `ART_GUARD_RENDER=1 tools/art_guard.sh`, then hand-off 2 to the integrator with the sha.

## Commands
- Unit: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_job_fx.gd -gexit`
- Real-input check: `godot --headless --path . -- --fresh --orbit --no-intro --fx-walk`
- Where the outline is drawn: `godot --headless --path . -- --fresh --orbit --no-intro --fx-outline-probe`
- Frames (one render at a time): `flock -o /tmp/gf-render.lock xvfb-run -a -s "-screen 0 1280x720x24" godot --path .
  --rendering-driver opengl3 --resolution 960x540 --fixed-fps 30 -- --fresh --orbit --no-intro --quality=0
  --fx-burst=/abs/dir --fx-burst-only=hexline,guide --orbit-time=0.33` (0.735 dusk, 0.0 night; `--fx-burst-xray` draws
  the outline through everything). Sequences: scoop, bale, sell, hex, robot, guide, hexline. Sheets: `tools/fx_sheet.py`.
