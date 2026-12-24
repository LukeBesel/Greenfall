# Merge queue: which pull request waits on what

Kept by the thread "Get finished work into the game". Last changed 23 Dec 2026, 22:35 UTC. GitHub is right where the two differ.

Only the lead pushes `team/lead` and builds the apps. Batches are put together and tested before that. Each batch holds the one before it.

| Batch | Branch | Holds | State |
|---|---|---|---|
| Up to twenty-three | `team/batch-twenty-three` | everything up to PR 318 | in `team/lead` (dc7e5d5a) and in the app |
| Twenty-four | `team/batch-twenty-four` | fifteen fixes from the bug hunt, the new opening rule for Tidewell and Rime | unit set and play-throughs passed. The lead tests it together with `team/looks-four` and pushes both |
| Twenty-five | `team/batch-twenty-five` | twenty-four, `team/looks-four`, PRs 322 (contains 319, 320, 321, 323), 329, 333, 335, 336, 337 | tested, its content is in twenty-six |
| **Twenty-six, the final one** | `team/batch-twenty-six` | everything below | CLOSED on 23 Dec, 23:00 UTC. 08de3fc22 passed the full test set and the save play-throughs, all 48 groups passed on 78f636347. c92ed877f (PR 388 and one number for Anvil's key strip) passed the full test set and 13 affected groups. Only fixes for real bugs still go in **Do not build 08de3fc22 to c92ed877f for Windows: no save reaches the disk there.** Repaired after that, with the other finds of the Windows laptop: the Codex page that could freeze, the skating round on Rime that never ended, the wagon stuck in front of Anvil's engine, three rare quits, the camera robot paid twice, films under Juno's pages |

## In the final batch

`team/lead` 4d873be9b, `team/looks-final`, twenty-five, and PRs 296, 298, 322, 326, 327, 330 to 333, 337, 339, 340, 342 to 350, 352 to 357, 359 to 361, 365, 367, 369, 372, 388, plus the single fixes from "Hunt bugs in the newest game". `docs/FINISHED.md` lists what must be true before the game counts as finished.

## After the finish

Lucas, 23 Dec: finish the game soon. So these stay out. Nothing in the game depends on them.

| PR | Branch | Why it is out |
|---|---|---|
| none | `team/playtest-saves` (the game open twice on one profile saves over itself) | large, and only with two windows on one computer. Planned for the first update |
| none | the other finds in `docs/PLAYTEST_REPORT.md` of `team/playtest`: Parts of the last minute when the newest save of one planet is damaged, the 1280x720 window under the taskbar of a 1366x768 screen, a power cut in the very first save, achievement counts for each planet | rare, or with a way out. Planned for the first update |
| 341 | `team/world-parcels` (an errand for each new planet) | ready and played on this batch by its thread, handed in minutes before the close. The full test set has not run with it. Planned for the first update |
| 366 | `team/rime-tracks` (Rime's fourth chapter, "The last tracks") | ready and translated, came minutes before the close. Planned for the first update. Only its fix to the lake chapter's test player is in |
| 362 | `team/tidewell-wind` (Tidewell's big wind chapter) | ready, came at the close. Planned for the first update |
| 368 | `team/planet-finishes` (films for each planet's finish) | came after the close. Planned for the first update. The finish moments of the final version work without it |
| 376 | a script error when leaving Tern Rocks | harms no player. Planned for the first update |
| none | `team/bug-hunt-room-in-room` (Lumi is let out of a closed room inside another room) | only seen in a built test room, at no real base. Planned for the first update |
| 378, then 379, 380, 381, 382 | the animals: 378 is the shared part and goes first, then Verdance, Ochre, Tidewell, Rime | need the newest batch, translations and a frame-rate check |
| 383 | the animals on Anvil | unfinished |
| 370, 371 | Tidewell's extras | unfinished |
| 373 to 375 | Ochre's extras | unfinished |
| 384 | the rest of the save work | smaller finds, not needed for the final version. Planned for the first update |
| 386 | Anvil's extras | draft, English only. Overlaps with the shared systems in the other extras (364, 370, 371, 373 to 375): choose one version of each shared system before any of them is merged |
| idea | Rime late: with the robot limit full, crews rest at finished bases until 90% clean | the player has to start the crew shuttle or send them by hand, else the last bases hardly move (0.01% a minute against 0.1%). Look at a hint, or let crews ride earlier. Pace only |
| idea | walk_travel at Garden Row: once in a while the prompt says "Build here: Workbench", but E picks up a cube lying there | seen three times on test computers, passes when repeated. Not traced; the test sets Lumi down and presses at once, and his prompt is kept for a moment, so it may be the test alone. A player presses E again |
| idea | in the packed app on the 2019 MacBook the first building of the rocket stopped the game once for 11.7 s, and the first start had a stop of 16.5 s | measured once by the second MacBook, 24 Dec. Nothing is lost, the game goes on. Look at what is made for the first time there |
| 364 | Planet 1's fun extras | planned for the first update |
| 363 | names of the weather sounds | goes in with 351 |
| 351 | `team/planet-weather` (each planet its own weather) | ready, planned for the first update. Changes the picture and frame rate on every planet and brings new shaders, so everything would have to be tested again |
| 325 | `team/access`, `team/access-26` | playable for everyone: planned as the first update after the finish. About 300 files and three shaders, too much to test tonight |
| none | `team/anvil-fun`, `team/anvil-night` (Anvil's third chapter, finished, not translated), `team/base-wake`, `team/clean-marks`, `team/rime-long` | not handed in as finished |
| 328 | `team/faster-tests` | not tested as a whole set. Clash: `tools/check_exit.sh` |
| 338 | `team/old-saves-log` | `docs/QA_LOG.md` only |

## Not to be merged now

| PR | Branch | Waits for |
|---|---|---|
| 269, 274 | `team/fewer-pipelines`, `team/title-still` | the lead's timing of a first start on the Mac. They go in together, never 269 alone. Clash: `systems/shader_warmup.gd` |
| 273 | `team/patched-mac-engine` | not in this batch and not needed by it. In the Mac app since a246f1780 by the coordinator's decision; Lucas informed 24 Dec 03:08Z; undo by reverting PR 273 and building again |
| 324 | `team/trailer` | only trailer and store tools, no clash. Nothing in the game waits for it |
| 254, 180 | `team/gpu-stress-tools`, `team/gpu-light-renderer` | stay drafts (graphics hang on the Intel MacBooks) |
| 195, 187, 265 | `team/simple-keys`, `team/planet-sounds`, `team/cradle-answers` | nothing: their game changes are in `team/lead`, can be closed |
| up to 156 | `game/*`, `ext*/*`, `fable/*` | old, from before 22 Dec. Not looked at by this thread |

The loading screen must keep its look: Lucas likes it as it is. `ui/loading_screen.gd` differs from `team/lead` in three lines that only decide who gets the mouse.

## How a batch is merged

1. Branch from the newest `team/lead`, or from the batch before it. Merge one pull request at a time.
2. Clash in `locale/`: take either side, then run `python3 tools/extract_strings.py`. All six languages must be complete afterwards.
3. Clash in an English sentence: keep the batch's side, then run `python3 tools/polish_words.py`, which puts the better words back.
4. Clash in `tools/words/ready.json`: keep the entries of both sides.
5. Compare `data/planets/anvil/planet.json` with its own branch. Git can merge it into broken JSON without reporting a clash.
6. Run `godot --headless --import --path .` twice, then `tools/run_tests.sh`. Run each failure again alone before calling it a fault.
