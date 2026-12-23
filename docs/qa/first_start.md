# The first start, step by step

23 Dec 2026. From opening the app to standing in the first world, with the graphics preparation left out (docs/qa/scene_freezes.md has that part). Measured in the cloud on the exported game, 4 cores, software Vulkan: **not a Mac or the Dell**. "Before" is this branch's starting point (PR 246) with the step report added.

## Before and after

Later starts, the middle of three runs before and of two after:

| Step | Before | After |
| --- | ---: | ---: |
| scripts, start sounds | 7.44 s | 5.67 s |
| title to New Game | 0.12 s | 0.12 s |
| scene file | 0.09 s | 0.12 s |
| graphics preparation | 0.00 s | 0.00 s |
| planet survey | 0.57 s | 0.53 s |
| the rest of the files | 8.26 s | 1.99 s |
| hubs, cells, field | 0.11 s | 0.11 s |
| far shell | 0.25 s | 0.25 s |
| textures held | 0.02 s | 0.03 s |
| surface copies | 0.00 s | 0.18 s |
| 172 meshes | 0.87 s | 1.02 s |
| start town | 3.16 s | 2.59 s |
| reach check, Lumi | 0.48 s | 0.46 s |
| depot, sites, hub, bench, crew | 0.23 s | 0.20 s |
| garden, green, HUD | 0.16 s | 0.18 s |
| upgrades, codex | 0.05 s | 0.05 s |
| sounds, robots, animals | 2.17 s | 0.09 s |
| yard systems | 0.92 s | 0.91 s |
| layers | 0.15 s | 0.17 s |
| shadows, files | 0.08 s | 0.08 s |
| near ground | 0.70 s | 0.41 s |
| junk | 2.09 s | 2.38 s |
| graphics preparation, the rest | 0.01 s | 0.01 s |
| **All of it** | **27.99 s** | **17.53 s** |

A very first start (no save folder, no caches): 33.0 and 33.6 s before, 23.4 s after.

**With the graphics preparation on, the whole first start is no shorter in the cloud**: 98 s before (team/lead) and 103 s after, then 87 and 80 s before, 79 and 81 s after. Software Vulkan compiles shaders on the same cores, for most of that time, and team/lead already read the files beside it. A Mac or a Dell takes 24 to 33 s for the scripts instead of 6, so the change should show there, but that is not measured yet.

Reading the last files beside the graphics preparation was tried too: 2.5 s less for the files, 2 s more for the preparation. Left out.

## What changed

| Change | Where |
| --- | --- |
| **The first world's files are read while the scripts compile.** Compiling uses one core, and the others were idle. About 150 of the 226 files are in by the time the scripts are | `autoload/FirstPicture.gd`, `data/first_files.json` |
| **Files are read on threads of their own.** Godot's `load_threaded_request` lets about a third of the workers load, which is one file at a time on a small computer | `systems/file_line.gd` |
| **A wait serves the renderer.** A model's file makes its pipelines on its thread and waits for the main thread, which used to answer once a frame. While the scripts compile it now answers at least as long as the last picture took: at 1920 x 1080 in the cloud a picture took longer than the 12 ms set aside, and the scripts and files weren't in after 60 s, instead of 11 s | `BuildBudget.wait_while`, `autoload/FirstPicture.gd` |
| **The made-up sounds ship ready-made** (9 MB). They were computed at every start | `audio/made_sounds.gd`, `audio/made/` |
| **Developer tools stay out of the start.** The game named them by class, so Godot compiled 55 scripts, a tenth of the code, that a player never uses | `DevHooks.tool()` |

## What is left

- **Scripts, 5 to 6 s here, 24 to 33 s in earlier runs on the Dell and the 2019 MacBook.** All the game's scripts name each other, so the first one pulls in every other, on one core. Less code at the start is the only way down that was found.
- **Start town, 2.6 s**, almost all work on the main thread in small pieces.
- **Junk, 2.4 s.** PR 245 is about this step.
- **Meshes, 1 s.** The thinned models could ship ready-made.

## When something changes

| Change | Then |
| --- | --- |
| The first world loads another file | `godot --headless --path . -s tools/first_start/files.gd` (`tests/test_first_picture.gd` fails until it is run) |
| The code of a made-up sound | `godot --headless --path . -s tools/first_start/sounds.gd` (`tests/test_made_sounds.gd` says so) |
| The game needs a developer tool | `DevHooks.tool("name")`, never the class name (`tests/test_start_scripts.gd`) |

## Measure it again

```
greenfall -- --load-report --no-intro --fresh --new-game [--no-preheat] [--many-files] [--no-first-files]
```

`[step]` lines give each step's time, the main thread's own share and what the rest waited for. `[file]` lines name a file that was waited for. `--no-preheat` leaves the graphics preparation out. `--many-files` makes a software renderer load files side by side, as a graphics card does. `--no-first-files` leaves out the reading beside the scripts.
