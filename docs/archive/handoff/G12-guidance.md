# Hand-off: track G12 guidance (paused 9 Dec 2026)

For a model that has never seen this track's session. Read `docs/archive/HELPERS.md` (rules, glossary, track list) and
`docs/qa/GUIDANCE.md` (every finding with frames, times and whose it is) first.

## Where it stands
- Branch `game/guide`, code at `cefce633` (this file is the only thing after it), draft PR #29. It sits on top of the
  integrator's `origin/wt/batch5` at `2f925992`. The tree was clean and compiles; nothing is half written.
- The integrator (main session) merges this branch into the batch; never push `claude/**`.

## The owner's words and the rulings worked under
- Owner, 8 Dec: "It should guide you easily through the game"; goals and story "walk you through simply without overdoing it".
- One guide at a time: one beam, one ring, one trail, one card (docs/ART_DIRECTION.md section 4).
- The beam's colour stays violet until the owner answers (he calls it "the purple beam"; the art bible says amber). Do not recolour.
- Track A5 (art/fx) owns the LOOK of the beam, ring, chevrons and hex outline; this track owns the logic in
  `story/waypoint.gd`, `story/tutorial.gd`, `story/tutorial_marker.gd`, `ui/objective_card.gd`, `ui/checklist_card.gd`,
  `ui/edge_arrow.gd`, `tools/clarity_log.gd`, `tools/check_guide.sh`. `tests/test_guide.gd` is the contract A5 keeps.
- Integrator, 9 Dec: one new thing at a time (at most 3 messages starting in 30 s, one new hint per 20 s); no side hints
  before the first robot; no "head home" line under a travel card; a step met before its card shows is skipped quietly; the
  visitor event is off until a step introduces the photo.

## Done and tested
- `story/waypoint.gd`: only one Waypoint draws (the card's first); the beam holds through flicker and moves by a fade
  (0.3 s hold, 0.2 s fade-out: gone from an old place inside 0.75 s, `tools/beam_audit.gd` judges at 0.9 s); the trail runs
  12 s for a place new to the player, when Lumi stands still 5 s, or on the nudge (`pulse()`); no trail onto Lumi's own spot
  (was "target vector can't be zero").
- `story/tutorial.gd`: the amber marker stays off places the beam marks; step 1 text "Fix the workbench  {interact}".
- `ui/edge_arrow.gd`: about 30 px at 960x540, dark rim, one swell on appearing.
- `ui/objective_card.gd`: amber mark; key chip under a checklist title; a far base's step line stays on the card; no "head
  home" line on a travel step; "Parts are buried in the trash. Dig where it beeps." when only Parts are short; no DONE beat
  for a step that ends before its card faded in.
- `ui/subtitles.gd`: the pace (`PACE_MAX` 3 in `PACE_WINDOW_S` 32 s, `HINT_GAP_S` 20 s, phase 5 = waiting), hints cut until
  the first robot (`hints_wait`), stale time for held hints (45 s).
- `story/objectives.gd` `_far_step`: "Clean the hexes round this base." (one line, six languages).
- `data/events.json`: wildlife_visit requires the flag `photo_taught` (nothing sets it).
- `tools/clarity_log.gd`: `FAULT(kind)` lines (empty, nothing, stuck, two, cards, mismatch, reach, late, burst);
  `--clarity-strict` exits 1; `--clarity-load-quit`; `--clarity-quit-at-far`. `tools/check_guide.sh` = job `guide` in
  `tools/check_exit.sh`.
- Numbers: `tests/test_guide.gd` 28/28. New Game to the landing at base 2 (autoplay, strict): 27.5 game minutes, 0 bursts
  (before: 4), 0 guide faults, busiest 30 s = 3 messages. `tools/check_exit.sh --only=guide,walk_opening,walk_home,walk_goals,
  walk_radio,walk_travel,walk_screens,walk_treasures`: all PASS on cefce633's content.

## Not verified
- The FULL `tools/run_tests.sh` has not run on cefce633 (last full run was on 38512e7: its failures were all the batch's own).
- Nothing was rendered for the last stage: the parts line, the missing DONE beat and the paced bar were not looked at in frames.
- Two tests were changed to follow the integrator's ruling and it had not yet confirmed them: `tests/test_onboard.gd`
  `test_story_goes_before_info_and_speech_before_both` (three messages, not four) and `tests/test_events.gd` (no visitor
  without `photo_taught`).
- Translations I filled myself (far-base line, step 1 line, parts line) are unchecked by the words track.
- No real Mac, no Retina screen, no real controller; all frames are software GL at 960x540, Low.

## Open, with owners (details in docs/qa/GUIDANCE.md)
- A5: the hex outline cannot be seen by day or night at "Clean the glowing hex" (on `origin/art/fx` cba95b93, not in the
  batch when this was written); the beam's look by day.
- G2: the landmark's own mark draws beside the card's beam at far bases (`planet/sites/hub_purpose.gd` `_mark`): 51
  `FAULT(two)` in an hour; `beam_audit` hub_fly_N short of the price; `walk_travel_all`.
- G1: "Objective complete" toast and chime for a step met before it shows; Glim's F key is taught nowhere now (its hint is
  cut as an early hint: put it on the "Repair Glim" card); the bale line and beam on every bale.
- G4: pad glyphs (key strip shows M / V / G, first workbench prompt says E on a controller).
- G10: check the three translated strings; checklist line 4 says "bench"; German "Brust" for the chest.

## Next three steps
1. When the integrator says A5's outline and G2's fixes are in the batch: merge `origin/wt/batch5`, re-import
   (`godot --headless --import --path .`: new classes fail to parse until then), run one strict hour from New Game through
   the ending ("Go home", the film): `godot --headless --path . -- --fresh --orbit --no-intro --autoplay --time-scale=8
   --clarity-log --clarity-strict --quit-after=2400`, and report every FAULT line.
2. Write the first-time-player read of the first 15 minutes into docs/qa/GUIDANCE.md: every moment the card, beam and
   outline leave a child unsure, each with a frame (`tools/shot.sh NAME --orbit --no-intro --step-shots=6
   --step-shots-checklist --step-shots-to=9 --step-shots-goals=0 --step-shots-tag=_x`, frames in screenshots/v9/).
3. Render and look at the last stage (parts line, a paced minute 7, a step met before it shows), then run the full
   `tools/run_tests.sh` and hand the sha to the integrator (send_message, at most 20 lines).

## Commands
- Guide tests: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit -glog=1 -gselect=test_guide.gd`
- The guide check alone: `tools/check_guide.sh` (or `tools/check_exit.sh --only=guide`)
- Far-base frame: `DELAY=170 tools/shot.sh NAME --orbit --no-intro --orbit-hop=9 --hop-skip --objective=16`
- Controller pass of the opening: `godot --headless --path . -- --fresh --orbit --no-intro --walk-opening --walk-opening-pad --walk-opening-no-reload`
