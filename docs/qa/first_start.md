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

## The title opens at once, over a picture of itself

On the 2019 MacBook a truly cold start took 170 s to the title, and 93 s of that were the title's own loading (54 s of shaders, 34 s of building). Of its 39 shader kinds, 35 are in its first picture, so nothing could be left out.

A first launch now shows the menu over a still picture of the stage (`ui/title_picture.png`), and the menu works. The stage is built behind it, a few milliseconds a frame, and fades in when it can be drawn. Play pressed before that leads on as usual: what is done by then is done, and the loading screen waits for the rest.

- **In the cloud** the menu is there 1.3 s after the scripts. The stage's shaders, build and pipelines took 23 s behind it. Its first pictures then took 59 to 65 s, one of them 45 s: software drawing, so **a Mac has to show whether the menu stops at that moment**. `--load-report` prints it as `[title] behind its picture`.
- **Later launches** are as before. `--no-title-picture` gives the old way on a first one.
- **A loading screen gives up on the shaders after 45 s without progress**, not after 45 s. On that MacBook they took 165 s, so the game went on without most of them and then stood still for up to 62 s at a time.

### Quick and slow computers
Measured on the 2019 MacBook, truly cold, High: the menu came at 90 s instead of 170 s and the film at 369 s instead of about 607 s. But the menu then stood still for up to 16 s at a time, and the film stopped for 14.0, 8.5, 5.9 and 5.3 s. (`--hitch`, used for that run, stops the picture itself for 0.7 to 1 s when it looks for new materials and leaves that out of its numbers, so shorter stops and the film's time on the clock say nothing.) A computer that slow is better off waiting first.

So the first four shader kinds are made one at a time behind the loading picture and timed. At more than 0.7 s each on average the computer counts as slow: it keeps the loading picture until the title is ready, and makes the world before the film. Otherwise the menu shows at once, still with one kind at a time, because Metal makes them in the order asked and the menu's own next one waits behind them. `--slow-start` counts any computer as slow; `--load-report` prints `[preheat] a kind takes`. **Whether 0.7 s is the right line has not been measured on a fast Mac.** A wrong guess there costs waiting, not stops.

## A new game: the world is made ready behind the film

On an M5 Mac, a first start built 120 shader kinds in 103 s, one after another, and each lit one took about a second whatever it was. So the biggest saving is not to wait for them. The opening film's first 75 seconds are space scenes on a stage of their own, which never draw the world.

A first start that leads into the film now waits for all the shaders (short), and for the pipelines of what the film shows. The world's pipelines are made while the film plays (`systems/behind_film.gd`).

| Cloud, one run each | Loading screen waits | Made behind the film |
| --- | ---: | ---: |
| before | 24.3 s for 120 kinds | none |
| after | 13.2 to 18.8 s for 54 kinds, and the shaders of the rest | the other 120, ready 25 s into the film |

- **If the world isn't ready at 75 s**, the film holds its last space picture and says "The first start takes longer. After that it is quick." A skip goes to black and waits there.
- **The film's own shaders come first.** Godot draws a thing with a long general shader until a short one for it is built. The rehearsal behind the loading screen asks for all of the film's (130), and the world's start only when they are there: 1.2 s into the film here, and none was asked for later.
- **Continue, a start without the film, and any later start** are as before.
- **The film's stage has no multisampling any more.** It made Godot build each of the stage's pipelines a second time, at first sight. On High and Ultra it draws 1.4 times as many pixels each way instead. Three moments compared on Low and High look the same.
- **What the film's stage draws is listed** in `film_...` of `data/shader_preheat.json`, with its kinds of meshes.

Not known yet: whether the film stays smooth on a Mac or the Dell while the world's pipelines are made. Here its longest gap in that time was 1.1 to 2.4 s, and the first pictures of the world took up to 29 s with no pipeline of the world left to make, which is software drawing. `--no-behind-film` gives the old way for comparison.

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
| What the film shows in space | `godot --headless --path . res://tools/first_start/film.tscn -- --write` (`tests/test_behind_film.gd` fails until it is run) |
| The title's stage, its camera or its light | `tools/first_start/title_picture.tscn` takes the picture again (the command is in its script) |
| The game needs a developer tool | `DevHooks.tool("name")`, never the class name (`tests/test_start_scripts.gd`) |

## Measure it again

```
greenfall -- --load-report --no-intro --fresh --new-game [--no-preheat] [--many-files] [--no-first-files]
greenfall -- --load-report --menu [--no-title-picture]
greenfall -- --load-report --intro --fresh --orbit [--no-behind-film]
```

`[step]` lines give each step's time, the main thread's own share and what the rest waited for. `[file]` lines name a file that was waited for. `--no-preheat` leaves the graphics preparation out. `--many-files` makes a software renderer load files side by side, as a graphics card does. The second line stops at the title, the third plays the film: `[behind-film]` says how long the world took behind it, `[intro] ran` how each shot ran. `--no-first-files` leaves out the reading beside the scripts.
