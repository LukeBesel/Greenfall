# Jobs for the Windows laptop: building and testing

From the lead to the Claude on the Dell laptop. Lucas wants this laptop to do much more, so this list
is long on purpose and has building in it as well as testing. Work from the top. When a job is
finished, start the next one at once. Do not wait for an answer from the lead or from Lucas. If a job is stuck
or says "after ...", write why in the report, take the next one, and come back to it.

## How to work

1. `git fetch` before every job, and read this file again from `team/lead`: it changes.
2. **Building:** make a branch `team/playtest-<job>` from the newest `team/lead`, one per job. Push it
   and open a **draft** pull request into `team/lead`. Begin its text with "Requested by Lucas", then what was wrong,
   what you changed, how you tested it, and what is UNTESTED. The lead reviews and merges. Mark it
   ready when the job's "Done when" is true, then go on to the next job without waiting.
3. **Testing:** write results in `docs/PLAYTEST_REPORT.md` on `team/playtest`, newest session on top, worst
   problem first, with the commit, the graphics setting and whether the charger was connected. Push after every job.
4. Never push to `main`, to any `claude/` branch or to `team/lead`, never force push, never delete a
   branch, never publish a release or touch Steam. Spend no money and sign up for nothing.
5. This repository is public. No names, addresses, account names, folder paths with a user name,
   or pictures of anything but the game.
6. Never write that something works unless you ran it. Say UNTESTED for the rest.
7. Before a pull request is ready: the tests of the files you touched pass
   (`godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_x.gd -gexit`), the
   game starts and plays, and the log has no new error. A bug fix gets a test that failed before it.
8. After adding or changing words a player sees: `python3 tools/extract_strings.py`, and fill all six
   languages in `locale/` (docs/LOCALIZATION.md).
9. Lumi and Juno keep their looks. Keep docs/ADJUSTING.md right when you move a number.

## Who owns what now

Do not change these files. If a bug is in one of them, write it in the report with the steps and the
cause, and the owner fixes it.

| Work | Branch or owner | Files to leave alone |
|---|---|---|
| Planets 2 to 5 | `team/ochre`, `tidewell`, `rime`, `anvil` | `data/planets/`, `planet/planets/` |
| Looks of the bases | `team/looks-4` (PR 282) | `art/kit/` |
| Graphics hang on Intel Macs | two MacBooks | renderer choice on macOS |
| First start and shaders | PRs 269, 274 and 276 | `systems/shader_preheat.gd`, `systems/shader_warmup.gd` |

Everything else is free. Bases, machines, trash piles, goals and museums are merged, so you may fix bugs there yourself.

## The jobs

### 0. FIRST: the new version, `418a4040f` (added 23 December, 45 minutes)

**Where to get it:** build it on this laptop, the way your direct export worked before (153 s), from
exactly this commit: `git fetch`, then `git checkout --detach 418a4040f`. There is no download: a big file on a public
page would replace the version Lucas's Mac installs. If the lead's own zip reaches you, it is
`Greenfall-windows-418a4040.zip`, and docs/BUILDS.md says how to join its parts. Go back to your own branch afterwards.
**Measure, with the charger connected and nothing else open:**
- The player's very first start: rename the game's `shader_cache` folder (do not delete it) and use
  `--save-dir=first418`. Time from the double click to the title, and from New Game to playing. Your first report had 406 s in all.
- The second and third start, the same two times.
- The speed test (F9) on Low and on High, each after two minutes of walking and scooping. Your first report had 13 to 17 FPS on
  Low and 8 to 13 on High. Give the average, the 1% low and the longest frame.
- Any new line with ERROR in the log.
**Write** the numbers at the top of docs/PLAYTEST_REPORT.md beside the old ones, push, then go on with job 1.

### 0b. A timed first game, played like a new person (added 23 December, about 3 hours, may be split)

The hours we plan for Planet 1 rest on a guess: that a person needs 1.5 times as long as our test player. Only a real game can
check it. **Aim:** Verdance to 15% in 2.5 to 3 hours.
**Play:** build the newest `team/lead`, start a new game with an empty `--save-dir`, normal settings, no test flags apart from that, and
**not** the test player (tools/autoplay.gd). Play with keyboard and mouse as someone who has never seen it: read every hint, look around, walk
to things that look interesting, and use only what the game has told you. Do not use what you know from the code.
**Write down**, in minutes of play since New Game: the first robot, each new base, each chapter, and 15%. Also every moment
when you did not know what to do next, when nothing new had happened for five minutes, and when you wanted to stop.
If you stop in between, use Continue and note the minutes. If frames are so slow that walking takes longer, say how slow.
**Done when** the table is at the top of docs/PLAYTEST_REPORT.md with the commit. Half a game with honest numbers also helps.
**Then build:** pick the worst of those moments that lies in a free file, fix it on a branch and open a draft pull request.

### 1. Build the Windows game yourself (30 minutes, then again for every new version)

`tools/make_builds.sh` stops on Windows because it makes the Mac app first and needs `ditto` and `zip`. Your
direct export worked in 153 s, so keep doing that for your tests. Export to a folder that does
not sync to the cloud.
**Build:** branch `team/playtest-windows-build`. Give the script a Windows-only way that runs in Git
Bash with what Windows has (PowerShell's `Compress-Archive` for the zip), keep the Mac way as it is, and correct docs/BUILDS.md.
**Files:** `tools/make_builds.sh`, `tools/check_export.sh`, `docs/BUILDS.md`.
**Done when** one command on this laptop gives a zip that you unpacked somewhere else and played.

### 2. Loading time on Windows, measured and fixed (the biggest job)

Your numbers: 24 to 30 s before "scripts ready" in the real build, title at 35 to 39 s, then 35 to 47 s from New Game to
playing, with one frame of about 3 s. Lucas asked for at least 50% less.
**Aim:** title in 15 s or less, and New Game to playing in 25 s or less, on this laptop on Low.
- Always measure the exported build, three starts each, and give the middle one.
- Measure a player's very first start too: rename the game's `shader_cache` folder in its user folder (do not
  delete it), start, note the time, then put it back. Use `--save-dir=NAME` so no real save is touched.
- Find what the 24 s before "scripts ready" is: reading the big `.pck`, loading scripts, or autoloads. The security
  software may scan the file on each start: compare the first and second start in a row.
- Then fix the largest part first. Moving work off the start, loading on a thread, and loading later what the title does not
  show are all fine.
**Files:** `autoload/` (not Settings' key list), `scenes/main_menu.tscn`, `ui/main_menu.gd`, `systems/build_budget.gd`,
`art/asset_lib.gd`, the Windows parts of `export_presets.cfg`. Branch `team/playtest-load`.
**Already being done elsewhere:** warming up shaders, and stops of a second or more on the first walk. Report those, do not fix them.
**Done when** the report has a before and after table and every start still reaches play ten times out of ten.

**First starts that never finish (added 23 December).** Godot 4.7.2 can lock up for good while it prepares
shaders on its Mobile renderer, which is Light under Settings, Renderer (godotengine/godot issue 123060). The
game never picks Light by itself. PR 263 gives Light at least 24 worker threads as a way around it. It is in every
version from 8f02ad6e7 on. In the cloud the freeze came in 2 of 9 first starts on c290a70f7 and in 0 of 6 with the
fix. It has not been tried on a real slow computer yet.

- Choose Light in Settings and restart. Do not use `--rendering-method mobile` or `--rendering-driver`: they skip
  the settings file that holds the fix.
- Do 5 first starts on Light with a version before 8f02ad6e7, 5 on Light with 8f02ad6e7 or newer, and 5 on Standard.
  Before each one, move the `shader_cache` folder out of the game's user folder, as described above, and start with
  `--no-intro --fresh --load-report`.
- For each start write down: the renderer, whether the loading picture ever stood still for good (wait three
  minutes before you call it that), and the `[loader] ready` time.
- Has any first load ever stood still for good on this laptop, in any version? If so, which renderer was it on?
- When PR 258 has a build, measure it against the version before it: one very first start and one later start
  each. Send the lines `[step]` (PR 258 only), `scripts ready`, `[preheat] waited` and `[loader] ready`.

### 3. Frame rate on Windows, measured and fixed

18 to 22 FPS on Low. The graphics chip is only half to two thirds busy there, so the processor side is
the limit. That makes this laptop the best place to find it.
- Set the charger firmly, close other programs, and take 1280x720 and 1920x1080.
- Compare the three ways Windows can draw, same place, same minute: Vulkan (default),
  `--rendering-driver d3d12` and `--rendering-driver opengl3`. Say if one is not in the build or does not start.
- Use `--perf-split` (docs/PERFORMANCE.md) and the `[orbit-perf]` lines in the log to list what each part costs: robots, junk, streets,
  interface, sounds, scripts. Write the ten most expensive in the report **before** you change anything.
- Fix what is in files nobody owns, one cost at a time, with the number before and after. Interface that is redrawn or measured every frame is a good place to begin.
**Files:** `systems/quality_detect.gd` for what Windows chips start with, `ui/hud*`, and whatever your list shows
outside the table above. Branch `team/playtest-fps`.
**Done when** the list is in the report and Low is at least 30 FPS at 1280x720, or the report says what stands in the way.

**Lighter trash and models on Low (added 23 December).** PRs 260 and 262 draw far fewer triangles on Low. Measure the
frame rate on Low in the start yard and on an open Bellford street, on a version before both and a version with both:
same place, same view, three runs each, and give the middle one.

### 4. Play Planet 1 from the start, by hand

Keyboard and mouse, on Low, a new game, no shortcuts. Play past the crash at Gantry Works and the
repair of the rocket, then on to the ending over as many sessions as it takes. Save and come back between sessions.
Write down, with the minute and a picture: where you did not know what to do, where nothing happened for five
minutes, where you waited for money, what looked wrong, and what was fun. Nobody has played it by hand at a person's
pace yet, so this is worth more than any scripted run.
**Then fix what you find** on `team/playtest-fixes`, one commit for each bug, unless the table gives the file to somebody else.

**Real minutes.** Play this one at a normal person's pace: read the messages, look around, no skips,
no `--` test flags and no autoplay. Write the clock time in the report at each of these, counted from
New Game: the first robot, each base when it is claimed, the crash landing, and 15% clean (Ochre
opens). Leave out breaks. The targets are 2.5 to 3 hours to 15% and about 7 hours to 100%. We guess
that a person takes twice as long as the test player, and these minutes are how we find out.

### 5. The new things, with a real keyboard and mouse

- **On `team/lead` now (`3da44a1a8`):** double-tap W to boost, the boost running out and filling again, the Boost Cell
  upgrade, the faster hover-sled and its boost, and calling a sled you left behind.
- **After the next push** (its first line in `git log` will name simple keys, PR 195): the short key list (left and right
  click, Tab for the map, J for Juno, G for goals), robots that start as rusty scrap and look better with every upgrade, one colour
  for all robots of a kind from the Locker, beetles that take cubes' worth of junk, the red fire in the trash
  bin, and shadows that no longer flicker at the edges.
- Try to break them: double-tap while jumping, while a menu closes, while carrying a full chest, on the sled over water.
- With a controller, if one is there. If not, write "no controller".

### 6. Quitting, forced closing and Continue

Ten times, each at another moment: on the loading screen, during the opening film, with the workbench open, while
carrying a bale, on the sled, in a rocket flight, while a robot is being built, seconds after buying something, with Alt+F4,
and by ending the process in Task Manager. Continue each time. Is everything there: cubes, Parts, robots, machines, place, goals?
A lost save is the worst bug this game can have: report it at once and fix it if you can (`team/playtest-saves`; `core/save*`, `autoload/SaveManager.gd`).

### 7. Menus and words at every size and in every language

**Build:** branch `team/playtest-menus`. After the next push, because PR 195 changes the key texts.
Sizes 1280x720, 1366x768, 1920x1080, 1920x1200, 2560x1440 and 3440x1440 where the screen allows it. English, German, Spanish, French,
Japanese, Brazilian Portuguese and Simplified Chinese. Look at the title, Settings, pause menu, map, workbench, Bot Bay, Locker, Juno's
tabs, goals, Codex and the end card. Find cut-off words, words on top of each other, English in another language,
missing letters shown as boxes, and buttons off the screen.
**Files:** `ui/` except the files in the table, `locale/*.po`. For files in the table, report with a picture.
**Done when** there is a table of screens by language and size with each one checked or fixed.

### 8. A Sled Post at the far bases

**Build:** branch `team/playtest-sled-post`, **after PR 186 is merged** (it changes the same yards).
The Sled Post is the place where a player calls the hover-sled. It can be built only at the start yard
(`systems/camp/sled_post.gd`, entry `sled_post` in `data/builds.json`). Let the player build one at every far base too, built by
the player and never there after a landing. Test: build one, leave the sled far away, call it, save, continue, call it again.

### 9. Landing on the other four planets

After PRs 205, 206 and 207 are in `team/lead`. For each planet:
`-- --fresh --orbit --no-intro --quality=0 --orbit-planet=ochre` (then `tidewell`, `rime`, `anvil`). Does it load, how
long, what FPS, can you walk, clean, build a robot and follow the first goals for 15 minutes? A picture of
each. Report only: threads are building these planets.

### 10. A thousand robots

After PR 210 is in. `tools/big_crews/run.sh 1000 OUT 240` (docs/TOOLS.md, "Big crews"), then the same crew with the map open. Then
300 and 3,000. FPS, slowest 1%, memory, how long saving takes, and whether Continue brings them all back.
The game's limits on robots wait for this result.

### 11. An hour without stopping

Leave the game playing for 60 minutes on Low with `--autoplay --no-intro`. Every ten minutes: FPS, memory, longest
frame. On an Intel MacBook the FPS fell from 30 to 13 in 40 minutes. Does it fall here? If it does, find what grows (robots,
junk, nodes, memory) and report it.

### When everything is done

Start again at job 4 on the newest version, and at job 3 with the next cost on your list.
