# Track G8 film: hand-off (paused 9 Dec 2026, owner's instruction)

For a session that has never seen this work. Read first: `docs/archive/HELPERS.md` (rules, track G8), `docs/ART_DIRECTION.md`
(on `origin/art/direction`), `docs/ADJUSTING.md` "The opening film", `CLAUDE.md` ("Opening film", "Ending film").

## Where it is
- Branch `game/film`, draft PR #33. Code head `7d5d850f` ("Ending: toasts wait for the film, the title on a plate over the
  last shot, a lower sun"); this note is one doc commit on top. `origin/wt/batch5` is merged in at `6289828d`.
- The integrator already merged stage 1 (`41f3798`) and stage 2 (`75bacad`) into `wt/batch5`. Stage 3 (`7d5d850f`) is NOT merged.
- The tree compiles and runs. Nothing is half written.

## Done and tested
- Opening film (`story/intro.gd`, `story/space_stage.gd`, `story/cradle_ship.gd`, `data/intro_shots.json`,
  `art/shaders/ark_dome.gdshader`, `art/shaders/vault_panel.gdshader`): the dome breaks as glass shards; the seed vault in the
  game's materials under one warm lamp (the art director approved it); a dim amber emergency lamp instead of the red beacon;
  breach and seal cameras out of Lumi's path; ark lamps and engines warm; a shadow side in space, exposure 1.0; Glim matte;
  the words track's two shorter lines ("wait", "keep"). The crash brief (data/objectives.json) is untouched and stays long.
- The ending (`story/verdance_ending.gd`, class `VerdanceEnding`): 45 s, five shots, six WREN lines, the title on the screens'
  plate over the last shot, credits, play goes on, the ark stays parked (also after a reload). It raises `BloomFinale.playing`,
  refuses to start over another story scene (`play()` returns null), holds toasts (`Subtitles.film_hold`, added in
  `ui/subtitles.gd`, the screens track's file), hides and stops the guide marks. The travel track wires it
  (`HomewardDirector.ending_tick`) and played it with real input in `--walk-travel` three times.
- Full `tools/run_tests.sh`:
  - on `41f3798` (stage 1): exit 0, GUT 1331 pass, check_exit 28 PASS.
  - on `a46cc26` (stage 2, batch `c9ba6f5b` merged): GUT 1719 pass, 3 fail (test_bloom_closed_release, test_end_card_overlay:
    batch state, the integrator reports them green on the merged head); check_exit 36 PASS, 3 FAIL (walk_travel_all, walk_input
    RB, beam_audit hub_fly_2..4: the batch's known reds).
  - on `7d5d850f` (stage 3): STOPPED at the pause. Up to the stop: no `[Failed]` line in the GUT output, check_exit 27 PASS,
    0 FAIL (incl. intro, rewatch, walk_opening, walk_travel + save/resume/end/back, walk_home, walk_goals, walk_screens);
    not reached: walk_travel_all, walk_input, beam_audit, walk_radio, walk_jump, old_planting, walk_stations, walk_treasures,
    guide and a few more. Log: screenshots/g8/run_tests5.log (not in git).
  - `tests/test_intro_film.gd`, `test_v11film.gd`, `test_verdance_ending.gd` (7 tests), `test_subtitles.gd`: pass on `7d5d850f`.
- Rendered and looked at (software GL, 960x540, Low; says nothing about a real GPU): `docs/art/g8_film_sheet.jpg` (whole film
  at `a46cc26`), `docs/art/g8_film_before_after.jpg`, `docs/art/g8_ending_sheet.jpg` (ending at `7d5d850f` from the start yard
  on a cleaned, regrown town). Subtitles show whole words in English, Japanese and Chinese at "I will find—".

## Not verified
- Stage 3 has no finished full run (see above).
- Nothing was seen on a real GPU, at High, or at 60 fps. Nobody has heard the film or the ending.
- The ending's toast hold and plate were rendered once with dev flags (`--life-clean=6,5 --life-grown`), not played from a real
  late save. The crash brief's subtitles were not re-rendered on the batch.
- The sound track's "quiet while the ending plays" (game/sound) and the ending's music were not run here.

## Next three steps
1. Merge `origin/wt/batch5` (0d1b9160 or later: it has the light track's warm low-sun horizon for clean air), re-render the
   ending and look at the last shot (film hour `FILM_HOUR` 0.728 in story/verdance_ending.gd); then a full `tools/run_tests.sh`
   and hand stage 3 to the integrator.
2. Show the art director the title plate (docs/art/g8_ending_sheet.jpg, frames 39 s and 41 s); revert to the title on black if
   it says so (git show 7d5d850f -- story/verdance_ending.gd has both forms).
3. Remaining looks, worst first: the sky shot over the town is still hazy (its `dust` 0.12 vs 0.4 made no visible difference:
   the veil is fog at height, the light track's); toy-like seedlings on the tray (`SpaceStage.build_tray`); the pod's entry
   flame (a flat cone, `Intro._fall_pose` / escape_pod fire); the ark is still simple flat shapes next to the town.

## Commands
- Film tests: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_verdance_ending.gd -gexit -glog=1`
  (same for test_intro_film, test_v11film). Checks: `tools/check_intro.sh`, `tools/check_rewatch.sh`. Everything: `tools/run_tests.sh`.
- Off-world shots as frames (6 min): `flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 960x540x24" godot --path .
  --rendering-driver opengl3 --resolution 960x540 --fixed-fps 10 res://tools/intro_preview.tscn -- --intro --quality=1
  --intro-frames=screenshots/g8/x/x --intro-every=10` (add `--intro-shot=ID --intro-to-t=S`, `--locale=ja`).
- World shots: same with `-- --fresh --orbit --intro --intro-shot=sky ...` instead of the preview scene.
- The ending on a clean town: `... -- --fresh --orbit --no-intro --life-clean=6,5 --life-grown --verdance-ending=14 --quality=1
  --intro-frames=screenshots/g8/e/x --intro-every=10`; headless: `--verdance-ending=4 --quit-after=70` (`[ending]` lines).
- Sheets: `python3 tools/intro_sheet.py DIR OUT --cols 6 --rows 5 --w 320`. After a killed render, `pkill Xvfb` (an orphan
  display server keeps /tmp/gf-render.lock).

## Rulings and open questions
- One ending, this film, played at base 1 after "Go home"; no end card after it (integrator; the owner may still veto the
  Cradle landing, which changes the five-worlds story: if so, cut to WREN's voice and the ark crossing the sky).
- WREN: 60 characters or fewer, whole words always; a weak signal is a line cutting off on a dash. Cyan is Lumi's alone,
  engines burn warm, no green lamps on machines, leaves do not glow (ART_DIRECTION).
- The hand-off frame's camera distance is the play camera's (the feel track), not the film's.
- Mine in other tracks' files: `scenes/slice_orbit.gd` (one line, `VerdanceEnding.on_world_ready`), `ui/subtitles.gd`
  (`film_hold`), `locale/*.po` (13 strings, six languages, machine drafts by this session), `tests/support/busy_stub.gd`.
- Local only, not in git: `.git/info/exclude` hides `screenshots/g8/`; `screenshots/check_old_ledger_save.log.load` is marked
  assume-unchanged because the test suite rewrites that tracked file.
