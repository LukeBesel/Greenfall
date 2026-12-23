# Merge queue: which pull request waits on what

Kept by the thread "Get finished work into the game". Last changed 23 Dec 2026, 20:25 UTC. GitHub is right where the two differ.

Only the lead pushes `team/lead` and builds the apps. Batches are put together and tested before that. Each batch holds the one before it.

**Pause:** the account's weekly limit is nearly used up and resets on 29 Dec, 19:00 UTC. No new batch is started before that. This page is enough to go on from.

| Batch | Branch | Holds | State |
|---|---|---|---|
| Seventeen to nineteen | `team/batch-nineteen` | PRs 285, 222, 287, 276, 228, 288 to 293, 281, 268, `team/looks-one` | in `team/lead`. Anvil's story after base 16 not yet played to its end |
| Twenty to twenty-three | `team/batch-twenty-three` (dd18310c) | PRs 294, 295, 297 to 318, `team/looks-two`, six fixes from `team/bug-hunt-*` | **in `team/lead`** (dc7e5d5a) and in the app |
| Twenty-four | `team/batch-twenty-four` | twenty-three, the newest `team/lead`, the newest `team/planet-hours`, `team/tidewell-travel`, `team/bug-hunt-round-one` (nine fixes), `team/bug-hunt-terns` | next one for the lead. Unit set done: 4,935 tests, 1 failed on the busy machine and passes alone (`test_worker_load.gd`), 2 retired. **Play-throughs not run on it** |

Twenty-four also corrects two play-throughs that failed on twenty-three because they were out of date, not the game: `walk_home` expected an old sentence ("Sell bales"), and `walk_museum` did not close the letter that now opens after a restart when the last find of a set was made just before. Both pass with the correction.

To finish twenty-four: `tools/check_exit.sh` on it, first the planets (its new leave rule and nine fixes touch them), then hand it over.

## Waiting, in the order to merge

Clashes were tried against twenty-four on 23 Dec, 19:50 UTC. "Texts" means the files in `locale/`, which rule 2 below settles. A branch without a pull request may still be growing: ask its thread first.

1. **PR 322, `team/screens`** (every screen and menu). It contains PRs 319, 320, 321 and 323, so merge only 322. It goes first, because every later branch that touches a screen clashes less afterwards. Clashes: texts, `data/achievements.json`, `robots/sphere/command_overlay.gd` and in `ui/`: ark_bridge, codex_screen, ending_stats, extras_panel, fabricator_panel, lumi_builder, lumi_preview, photo_mode, profile_picker, record_controls, settings_panel, tunes_picker. How to settle them:
   - The look, sizes and layout come from 322; the English sentences come from the batch (PRs 300 to 317).
   - Codex, old TVs: keep the batch's loop over all planets, drawn with 322's `section()` and `shelves()`.
   - Controller fixes of PR 318 stay: `Settings.last_pad_device` in lumi_preview, `_tips()` in record_controls, `_close_tip()` in tunes_picker. `tests/test_controller_play.gd` checks them.
   - ending_stats: take 322's `_fit()` and remove the batch's `_grid` and its early `_fit()` call.
   - `ui/loading_screen.gd` must stay exactly as on `team/lead`. Lucas likes it as it is.
   - A script that settled all fourteen files on 4145610e is in the project's files: `merge/resolve_screens_pr322.py`. The result was not tested.
2. **PR 329, `team/words-late`** (the newest texts read once more), no clash. **PR 328, `team/faster-tests`** (a walk that is cut off now fails, the longest walk takes half the time): clash in `tools/check_exit.sh`, keep the new groups of both sides; not tested as a whole set.
3. **Chapters with a pull request, no clash with twenty-four:** PR 333 `team/ochre` (six side moments, contains every `team/ochre-m-*` branch, 14 test files pass; goals and translations still to come), PRs 326 and 327 `team/anvil-chapters`, `-2` (327 needs 326), PRs 330, 331, 332 `team/rime-night`, `-lake`, `-hall`. They may clash with each other in the planet's route and texts. Check the JSON of Anvil and Rime after each one.
4. **No clash, small, one shared base each:** `team/base-wake`, `team/planet-weather`, `team/anvil-fun`, `team/clean-marks`, `team/new-sounds`, `team/looks-ways`, `team/looks-ways-tidewell`, `team/looks-ways-rime`, `team/looks-ways-anvil`, `team/looks-ways-ochre`. Wait for their threads to call them finished.
5. **PR 296, `team/late-goals`** (big things to buy late). No clash. Its prices are placeholders until its thread has set them. PR 334 `team/late-models` has models for it that the game doesn't use yet.
6. **PR 336, `team/tidewell-fixes`** (longer whale song, old saves, faults of the later chapters; contains `team/tidewell-review`) and **PR 335, `team/flashback-ochre`** (two small fixes to Ochre's old TVs). No clash: 336 is built on twenty-four. Both can go in before everything else.
7. **`team/planet-animals`, then `-verdance` and `-tidewell`.** Clashes: `core/planet_files.gd` and its test (keep the entries of both sides), and Tidewell's `hooks.gd`.
8. **`team/planet-finishes`.** Clash: texts only.
9. **More for Ochre and Rime without a pull request:** `team/ochre-fun`, `team/rime-long`, `team/rime-jobs`. Clashes: texts, `tools/words/ready.json` (keep both sides by key), Rime's `planet.json` and `route.json`. Twenty-four has the new leave rule (share plus `rime_exit`): keep that step last before the way on.
10. **PR 325, `team/access`** (playable for everyone, not fully tested) goes last: it touches over 200 files. Clashes: texts, `autoload/Settings.gd`, `scenes/slice_orbit.gd`, the story films, and about ten screens, most of which 322 changes too. Better: its thread merges the batch with 322 first.

## Not to be merged now

| PR | Branch | Waits for |
|---|---|---|
| 269, 274 | `team/fewer-pipelines`, `team/title-still` | the lead's timing of a first start on the Mac. They go in together, never 269 alone. Clash: `systems/shader_warmup.gd` |
| 273 | `team/patched-mac-engine` | **a decision by Lucas. Do not merge** |
| none | `team/looks-three`, `wip-trash-piles` | the lead tests these two itself |
| 324 | `team/trailer` | only trailer and store tools, no clash. Nothing in the game waits for it |
| 254, 180 | `team/gpu-stress-tools`, `team/gpu-light-renderer` | stay drafts (graphics hang on the Intel MacBooks) |
| 195, 187, 265 | `team/simple-keys`, `team/planet-sounds`, `team/cradle-answers` | nothing: their game changes are in `team/lead`, can be closed |
| up to 156 | `game/*`, `ext*/*`, `fable/*` | old, from before 22 Dec. Not looked at by this thread |

## How a batch is merged

1. Branch from the newest `team/lead`, or from the batch before it. Merge one pull request at a time.
2. Clash in `locale/`: take either side, then run `python3 tools/extract_strings.py`. All six languages must be complete afterwards.
3. Clash in an English sentence: keep the batch's side, then run `python3 tools/polish_words.py`, which puts the better words back.
4. Clash in `tools/words/ready.json`: keep the entries of both sides.
5. Compare `data/planets/anvil/planet.json` with its own branch. Git can merge it into broken JSON without reporting a clash.
6. Run `godot --headless --import --path .` twice, then `tools/run_tests.sh`. Run each failure again alone before calling it a fault.
