# Merge queue: which pull request waits on what

Kept by the thread "Get finished work into the game". Last changed 23 Dec 2026, 21:05 UTC. GitHub is right where the two differ.

Only the lead pushes `team/lead` and builds the apps. Batches are put together and tested before that. Each batch holds the one before it.

The account's weekly limit is nearly used up and resets on 29 Dec, 19:00 UTC. Work can stop at any moment; this page is enough to go on from.

| Batch | Branch | Holds | State |
|---|---|---|---|
| Up to twenty-three | `team/batch-twenty-three` | everything up to PR 318 | in `team/lead` (dc7e5d5a) and in the app |
| Twenty-four | `team/batch-twenty-four` | fifteen fixes from the bug hunt, the new opening rule for Tidewell and Rime | unit set and play-throughs passed. The lead tests it together with `team/looks-four` and pushes both |
| Twenty-five | `team/batch-twenty-five` | twenty-four, `team/looks-four`, PRs 322 (contains 319, 320, 321, 323), 329, 333, 335, 336, 337 | unit set done. **Waits for a fix:** with a controller the Bot Fabricator can't be started (thread "Polish every screen and menu") |
| Twenty-six | `team/batch-twenty-six` | twenty-five, the newest of PR 333, PRs 326, 327 (Anvil's two chapters), 330 to 332 (three Rime chapters), 296, 340, 344, 345 (big things to buy late), 346 | unit set running. **Waits for** about 220 translations of Anvil's chapters |

## Waiting, in the order to merge

"Texts" means the files in `locale/`, which rule 2 below settles.

1. **PR 339, `team/codex-museums`** (44 new finds, new models, 116 better texts). Its new finds have no place in the Museum yet, and its texts have no translations. Clashes: `data/codex.json`, `data/eggs.json`, `data/events.json`, `story/eggs.gd`. For the sentences take 339's: its thread rewrote them on purpose, later than PRs 300 to 317.
2. **PR 343, `team/crew-finds`**, needs 339 first. Its finds are not in the Museum yet either.
3. **PR 342, `team/rime-fun`**: work in progress.
4. **PR 341, `team/world-parcels`** (one errand for each new planet). No clash. No translations yet, `tools/extract_strings.py` needs a rule for `data/parcels/`.
5. **PR 328, `team/faster-tests`** (a walk that is cut off now fails). Clash: `tools/check_exit.sh`, keep the new groups of both sides. Not tested as a whole set.
6. **PR 338** (`docs/QA_LOG.md` only) and **PR 334, `team/late-models`** (already used by 340, 344 and 345; check what is left of it).
7. **No pull request yet, ask the thread first:** `team/base-wake`, `team/planet-weather`, `team/anvil-fun`, `team/clean-marks`, `team/new-sounds`, `team/looks-ways` and its four planet branches (no clash on 23 Dec, 19:50 UTC); `team/planet-animals` with `-verdance` and `-tidewell` (`core/planet_files.gd` and its test: keep the entries of both sides); `team/planet-finishes` (texts only); `team/ochre-fun`; `team/rime-long` and `team/rime-jobs` (Rime's `planet.json` and `route.json`; `rime_exit` stays the last step before the way on).
8. **PR 325, `team/access`** (playable for everyone, not fully tested) goes last: it touches over 200 files and most of the screens PR 322 changes. Better: its thread merges twenty-five first.

## Not to be merged now

| PR | Branch | Waits for |
|---|---|---|
| 269, 274 | `team/fewer-pipelines`, `team/title-still` | the lead's timing of a first start on the Mac. They go in together, never 269 alone. Clash: `systems/shader_warmup.gd` |
| 273 | `team/patched-mac-engine` | **a decision by Lucas. Do not merge** |
| 324 | `team/trailer` | only trailer and store tools, no clash. Nothing in the game waits for it |
| 254, 180 | `team/gpu-stress-tools`, `team/gpu-light-renderer` | stay drafts (graphics hang on the Intel MacBooks) |
| 195, 187, 265 | `team/simple-keys`, `team/planet-sounds`, `team/cradle-answers` | nothing: their game changes are in `team/lead`, can be closed |
| up to 156 | `game/*`, `ext*/*`, `fable/*` | old, from before 22 Dec. Not looked at by this thread |

`ui/loading_screen.gd` must stay exactly as on `team/lead`: Lucas likes it as it is.

## How a batch is merged

1. Branch from the newest `team/lead`, or from the batch before it. Merge one pull request at a time.
2. Clash in `locale/`: take either side, then run `python3 tools/extract_strings.py`. All six languages must be complete afterwards.
3. Clash in an English sentence: keep the batch's side, then run `python3 tools/polish_words.py`, which puts the better words back.
4. Clash in `tools/words/ready.json`: keep the entries of both sides.
5. Compare `data/planets/anvil/planet.json` with its own branch. Git can merge it into broken JSON without reporting a clash.
6. Run `godot --headless --import --path .` twice, then `tools/run_tests.sh`. Run each failure again alone before calling it a fault.
