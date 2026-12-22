# Track G1 "goals": handoff (paused 9 Dec 2026)

Branch `game/goals` (draft PR #37, not to be merged from the PR: the integrator merges tracks).
It contains `wt/batch5` 218bd23 plus the work below. Read `docs/archive/HELPERS.md` (rules, file ownership) and the
"8 Dec, track G1" section at the top of `docs/archive/ROADMAP.md` first.

## Done and tested
- Planting removed from play; clean ground greens by itself (owner item 117). Save version 7 (`SaveManager.drop_planting`);
  main's version 6 is `drop_offline`. Saves of version 5 and 6 load (`tools/check_old_planting_save.sh`,
  `tools/check_clock_save.sh` sixth load, `tests/test_planting_gone.gd`).
- Regrowth fix: a cleaned cell lost its ground green, grass and trees when its first self-sown plant came up
  (`plants/cell_verdure.gd` `target_of` and `seed_all` count states 1..4; `plants/garden.gd` `_recount` leaves the globe
  cell at state 1 while `AutoGrow.on()`). Board: `docs/qa/g1_regrowth_before_after.jpg`. The art track (art/light
  59bde02) has the same rule in cell_verdure.gd: take its side on conflict.
- `PlanetData.set_green`: a greened cell counts as clean at once (the planet's clean share jumped on reload).
- Lush is its own stage, 180 s after Blooming (`plants/hex_levels.gd` `_sample_all`; `tests/test_auto_grow.gd`).
  Measured after cleaning, game seconds: Grassy 90-170, Blooming 190-290, Lush about 500, Thriving 550-900.
- Goal chain: "Clean 10 hexes" before "Build a Haul Bug" (`data/objectives.json`; order tests in test_v6pace, test_v10pace).
  Bale line and its beam only for the first 3 bales sold at home (`story/objectives.gd`, `BALE_LINE_SALES`).
  Map hint at the second clean hex (`planet/orbit_layers.gd` `_map_hint`; test in `tests/test_goals.gd`).
  HUD says "HEX n% CLEAN".
- Prices: late prices back at main's; Mk III costs cubes only (100K); base 2 costs 80 Parts (was 150).
- Pacing (autoplay, bot minutes; a person is about 2x slower): first robot 6.9-7.4, Haul Bug 14.9-16.0, base 2 19.1,
  rocket 24.4-29.5, bases woken 31-34 / 41.5 / 49.9 / 62.4 / 70.8, "Go home" card at 70.9. Longest card wait 7.6 min
  (wake base 5). Bloom Core beats at 22.6 / 50.1 / 61.0; the 100% beat did not play before the sixth base.

## Test state
- Full `tools/run_tests.sh` ran on fdd1968. GUT 1685 of 1689; the 4 failures also fail on wt/batch5 itself:
  test_bloom_closed_release (old save with the milestone), test_end_card_overlay (2 tests), test_one_planet
  (Codex lists four robots "on Rime/Ochre/Tidewell/Anvil").
- check_exit on fdd1968: red and also red on wt/batch5: `walk_travel_all`, `beam_audit` (hub_fly_2/3/4 "short of the
  price": the fly step has no price any more, the beam stands on the rocket). `walk_input` was red on both; fixed in
  the walk afterwards and passes alone. `walk_travel` and `walk_opening` had no result recorded (an earlier killed run
  of mine was still alive and shared the result files); both pass when run alone. The other 30 steps passed.
- AFTER that full run, NOT covered by a full run: the base 2 price (80 Parts), and walk changes in
  `tools/walk_home.gd` (base 2 part reads the price; `_goto` waits out the previous step's "DONE" flash) and
  `tools/walk_input.gd`. Run alone afterwards: all GUT (same 4 failures), walk_home parts base2, haul, research1,
  hex20, base3 (pass). The whole walk_home was not rerun after the last `_goto` change.

## Not done (routed to this track, still open)
- Text rewrites from the words track (glossary: trash, base, rocket, workbench, robot, map; "Buy the Baler"; new WREN
  lines): not applied; I asked that the words track applies them after this branch is merged.
- One guide at a time (amber, one beam or the hex outline, never both); thin amber hex line (`story/objective_hex.gd`).
- One owner of the finished-hex moment (hex_levels label and ring, cell_verdure ring, streak ring, FeelFx.hex_done).
- Wake reasons and gifts that still point off the planet (`data/story_reasons.json` hub_fly_N, "Rocket piece: ...").
- Play-tester items: the first-robot stretch (one bale loop), late rewards out of scale ("+60 cubes" at x525).
- Core beats can start while Lumi works or flies; consider holding a beat until Lumi stands idle (`story/core_charge.gd`).
- Review of the planet thread's `story/objectives.gd` changes (only wren.gd and subtitles.gd were read).

## Not verified
Anything on a real Mac, by ear, or at a person's pace. Renders here are software GL at 960x540, Low.

## Next three steps
1. Full `tools/run_tests.sh` on the branch head, with nothing else running on the machine and no stale
   `check_exit.sh` alive (`pgrep -fa check_exit`); compare any red with wt/batch5.
2. A full pacing run to confirm base 2 and Mk III on one run:
   `godot --headless --path . -- --fresh --orbit --no-intro --autoplay --time-scale=8 --clarity-log --keep-report --quit-after=7000 --save-dir=NAME > run.log`
   then `python3 tools/cadence.py screenshots/autoplay_report_NAME.json run.log` (the bot idles on "Go home": stop it
   there or read the `[Campaign]` lines).
3. The open list above, starting with one guide at a time and the finished-hex moment.

## Commands
- Goal checks: `--walk-goals`, `--walk-home [--walk-home-only=base2,haul,...]`, `--walk-input --glim --orbit-sled=1`
  (all `godot --headless --path . -- --fresh --orbit --no-intro ...`).
- Regrowth numbers: `... --life-clean=5,1,162,-162 --orbit-spawn=162,-162 --life-report --time-scale=20 --quit-after=70`.
- Regrowth render: `DELAY=640 TIMEOUT=1500 tools/shot.sh NAME --orbit --no-intro --no-hud --life-clean=5,1,162,-162 --life-report --time-scale=20 --life-tour=screenshots/g1/x --life-tour-start=110 --life-tour-stops="162,-162,0,0.45,200,12,-0.3"`.

## Rulings in force
Owner, 8 Dec: looks and feel first, no bugs, one planet (Verdance ends the game: six bases awake, "Go home", the
ending film), easy guidance (one card, one beam, no bursts). Never loosen a test to get green. Push only `game/goals`.

## Requests from the integrator that arrived unread before the pause (none started)
Newest base to merge first: `wt/batch5` (2f925992 or later; it already contains this branch up to 9dad478, with
A4's side of plants/cell_verdure.gd). In the integrator's order of urgency:
1. `tools/walk_home.gd` `_reload`: "shuttle just built: saved and loaded (kill)" failed on GitHub (count 35 / 600 ->
   300 / 600). `cubes_loaded` is read only after `_wait_world()`, so cubes the crew sells while the world builds
   count as made up by the load. Read the purse at the moment the save is applied and account later cubes through
   `_on_cubes` (loaded == file; compared == loaded + payments seen). Also answer: do robots work and sell while the
   loading screen still covers the world (`w.building` true)? If so, that is a game question (hold the crew?).
2. Possible save fault (from the perf track): `systems/achievements.gd` runs with PROCESS_MODE_ALWAYS and its scan
   wrote the OLD world's plants into a state being restored. Check quit-to-title + Continue, profile switch, New
   Game from a running game, the film's rewatch: can one profile's finds / Codex / achievements land in another's
   save? Prove either way with a test (two profiles, different finds, switch, compare); fix at the cause.
3. Reward size: at 24.9 min "+4.6K cubes" paid the 2K rocket at once (achievement "A District in Bloom"?). No
   reward bigger than about a third of the price the current step is saving for; check all achievements.
4. Haul Bug waiting bar: the play-tester still saw it on batch 5 before this branch's order was in. Show clarity
   log lines that it is gone; if not, make the plans arrive because of the ten hexes, not time
   (`data/research.json` story_unlocks `haul_rig` `when`).
5. One message for one build ("Workbench Mk III: Research Desk built..." beside "Built: Workbench...").
6. Steps that arrive already done ("Clean 20 hexes 20/20"): skip silently (agree with the guidance track).
7. Names: ROCKET everywhere (no "shuttle" in player text), "workbench" never "bench". The words track (game/words)
   edits goal wording itself (table in its docs/qa/words/stage6.txt): text is theirs, data is this track's.
8. "Bloom Core", "District", "Thriving" are never taught: teach each in one plain line at first use or drop the word
   (integrator's lean: Bloom Core and District go, "thriving" becomes "green"; one number the player follows: clean %).
9. Bloom Core beats fire while the player flies or scoops: hold a beat until Lumi stands idle on the ground.
10. Controller: with one tool, decide what RB / the tool-cycle keys do and check the hotbar, key hints and rebind
    list for seed / water leftovers (this branch's walk now treats the bumpers as zoom keys: confirm that rule).
Known red on the base at that time, not this track's: walk_opening_spots, walk_travel, walk_travel_all, beam_audit,
test_bloom_closed_release, test_end_card_overlay.
