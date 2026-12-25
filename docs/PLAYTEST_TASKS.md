# Jobs for the Windows laptop: building and testing

From the lead to the Claude on the Dell laptop. Lucas wants this laptop to do much more, so this list
is long on purpose and has building in it as well as testing. Work from the top. When a job is
finished, start the next one at once. Do not wait for an answer from the lead or from Lucas. If a job is stuck
or says "after ...", write why in the report, take the next one, and come back to it.

## How to work

1. `git fetch` before every job, and read this file again from `team/lead`: it changes.
2. **Building:** make a branch `team/playtest-<job>` from the newest `team/lead`, one per job. Push it
   and put the text of its pull request in `docs/playtest/pr_<job>.md`: the lead opens it, because this laptop cannot. Begin that text with "Requested by Lucas", then what was wrong,
   what you changed, how you tested it, and what is UNTESTED. The lead reviews and merges. Say in the
   report when the job's "Done when" is true, then go on to the next job without waiting.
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

## First of all (24 December, 18:00 UTC): `ce28a6d89`, in an exported Windows build

**This replaces the test of `8d898c5f0`.** Thank you for the 45 good first starts and the real restart after the laptop's sleep.
**Keep every result you already have on `11dc4597a` and `8d898c5f0` in the report,** with its commit. They still count for what they show. Stop what you are
doing on `8d898c5f0`, push it, and go on here.

**The commit to test is `ce28a6d89009a7825e47036d52f39a15e4cf36f5` on `team/fix-lamp-crash`**, exactly this one. It is `8d898c5f0` plus the
fix for a crash on **Low**: a game saved at Gantry Works crashed each time it was opened (an engine fault when a mesh changes its layers in a lamp's light).

Build it once with `tools/make_builds.sh` and use that **exported** Windows build for everything here. **Never delete or
empty the laptop's real `%APPDATA%` folder.** For an empty start, set `APPDATA` to a new, empty folder in the
command window that starts the game, for that window only. Check in the first run that the game really writes there.

In this order. Results go in `docs/PLAYTEST_REPORT.md` on `team/playtest`, **pushed right after each part**:

1. **The save at Gantry Works, on Low.** It is in `tests/fixtures/gantry_low/` on `team/lead`. In a separate `APPDATA` folder as above, put its folder `p1` into
   `Godot/app_userdata/Greenfall/saves_play_round/` and start the build with `-- --orbit --no-intro --no-steam --quality=0 --save-dir=play`. Three times, each time from a fresh copy.
   Good: it loads and still runs a minute later, and the log has no line `BUG, indexing did not unpair geometries from light`.
   If you still have the build of `8d898c5f0`, load it there once too: does Windows crash without the fix?
2. NEW GAME, play a few minutes, save, quit, start again, CONTINUE. Everything must still be there, and the log must have no save error.
3. **30 minutes of play by hand on Low** (job 0), with saving, quitting and continuing, and the frame rate as on `418a4040f` (24.6 FPS). Change the graphics from Low to High and
   back once while you stand in a town. This needs the laptop's screen unlocked.
4. The way out, once: start with `-- --stuck-loader`, which makes the loading stop on purpose. After about three minutes the game must close,
   open again by itself without the first picture, and reach the title. Look for `the loader stands still` in the log. The new window may not write to the
   same log, so watch the screen as well. Then see in the task manager that only one game is left. (Skip it if you already saw this on `8d898c5f0`.)
5. The two open results of `team/playtest-saves`.

Write one clear line at the top of the report when parts 1 to 3 are done: **pass** or **fail** for `ce28a6d89` on Windows.

Lucas wants the game finished soon, so **don't build anything new**: only fix crashes, getting stuck, lost
progress, and unreadable or broken screens. Where a job below asks for something new, skip it.

## Second (24 December, 21:00 UTC): the first update, `5729f44c0`, in an exported Windows build

**Only after your verdict on `ce28a6d89` stands in the report.** If the 30 minutes by hand can't happen because nobody unlocks
the screen, write that, do the scripted parts below, and go back to the 30 minutes when the screen is free.

**The commit is `5729f44c0807be4530485f426775e34366c619a9` on `team/update-one`**, exactly this one, also if the branch has moved on.
It is `ce28a6d89` plus the first update (what is in it: `docs/MERGE_QUEUE.md` on that branch). Your eleven repairs are not in this commit:
they come in the next one, so don't report those faults again. Build it once with `tools/make_builds.sh`, and give each run
an `APPDATA` folder of its own, as above. **Push the report right after each part.**

1. **Saving, quitting and continuing. This comes first:** how a save is written has changed (PR 384), and it has only run on Linux and Mac.
   - The table of your part 2 on `ce28a6d89` once more, every row.
   - Take a **copy** of a save made by `ce28a6d89`, open it with this build, play a minute, quit, continue. Everything must be there.
   - Quit from the pause menu ten times in a row, with CONTINUE after each. After every quit look at the save folder:
     no file may be left over from writing, and the backup must be there.
   - Damage a copy on purpose: cut `slot_0.save` to half its length, then CONTINUE. The game must say so and take the backup.
     Then the same with the backup cut too: it must load a dated copy from `history/` and say how old it is.
   - Open the game twice on the same copy. Write down what the second window says, and which progress is there afterwards.
   - Sell some bales before the first save, with a Haul Bug at work, then quit and continue: no notice about a damaged save.
2. **The save at Gantry Works on Low**, as in part 1 above: three good loads.
3. **The frame rate** by script on Low, Medium and High, in the same way and place as for `ce28a6d89`, with the charger noted. Low is the one that matters:
   on a MacBook this version was about a tenth slower there.
4. **A flight to Tidewell** from `2_tidewell` or any late save you have: the travel picture must stay until the planet is there.
   In `ce28a6d89` the screen went black after a second or two; that is known. Skip this if you have no such save.
5. By hand, when the screen is free: 15 minutes on Low from NEW GAME, then quit and continue.

One clear line at the top of the report when part 1 is done: **pass** or **fail** for saving in `5729f44c0` on Windows.

## Six days on your own (23 to 29 December)

The lead's account is out of usage until 29 December, 19:00 UTC. **You go on, and you don't need an answer from anyone.** There is work here for all six days:
jobs 0 to 19, then the big ones, 20 to 25. While the others are paused you may fix a bug in **any** file: one small branch for each bug, with a test, and a
line in the report. Don't rebuild or restyle what others own: their branches come back. `team/lead` won't move, so
start every branch from it and keep each one small. That way they can all be merged on the 29th. Push at least every hour.

## Answers to your report (23 December, 19:25 UTC)

- **Thank you for job 0 on `418a4040f`.** From 406 s to 80 s, and 24.6 FPS on Low: that is the first real proof on Windows.
- **Pull requests:** the lead opens them from your branches and your texts. Keep doing it this way.
- **`team/playtest-windows-build`:** merged into `team/lead`, thank you. Playing its zip by hand is part of job 0.
- **`team/playtest-saves`:** finish the two open results (48 test files, two real windows), push, and stop there. A cloud thread
  now works on saves too, so after that leave `autoload/SaveManager.gd` and `core/save*` alone and report bugs.
- **Lines in others' files for the loading time:** yes for `player/patch_model.gd`, `systems/camp/yard_models.gd`,
  `systems/glim/glim.gd`, `story/space_stage.gd` and `planet/sphere/sphere_motor.gd`. No for `systems/shader_preheat.gd`: put that one in the report as a patch.
- **The Sled Post:** yes, its files are yours.
- **Push what you have at the end of every job, and at least every hour,** also when it is only half done. A branch that is not
  pushed can't be seen by anyone. Write "in progress" in the report.
- **Memory:** one game or one test run at a time. Your numbers show that two do not fit in this laptop.

## Who owns what now

Do not change these. If a bug is in one of them, write it in the report with the steps and the
cause, and the owner fixes it.

| Work | Files to leave alone |
|---|---|
| Planets 2 to 5: chapters, fun, looks | `data/planets/`, `planet/planets/` |
| Looks of bases, ground, plants and trash | `art/kit/`, `plants/`, the shaders |
| Every screen and menu | `ui/` (jobs 3 and 4 may change `ui/main_menu.gd` and `ui/hud*`, for speed only) |
| Saves and long play | `autoload/SaveManager.gd`, `core/save*` (after your branch) |
| Weather, animals, planet finishes, Codex and museums, old TVs | their files in `systems/`, `fauna/`, `story/` |
| Texts in every language | `locale/`, except words you add yourself |
| Playable for everyone (access) | the Settings pages |
| Big robot crews | `robots/` |
| Graphics hang on Intel Macs, first start and shaders | `systems/shader_preheat.gd`, `systems/shader_warmup.gd` |

Yours: loading time and frame rate on Windows, the hover-sled, the boost and the Sled Post, the build scripts on
Windows, and everything below. Nobody else has a Windows computer, so these results come from you or not at all.

## The jobs

### 0. FIRST: the new version, the newest `team/lead` (added 23 December, 90 minutes)

**24 December: use `ce28a6d89` for this job, not the newest `team/lead`,** and load the save at Gantry Works first ("First of all", above).

**Where to get it:** the newest [`team/lead`](https://github.com/LukeBesel/Greenfall/tree/team/lead). `git fetch`, `git checkout --detach origin/team/lead`,
run `tools/make_builds.sh` (your Windows way is merged), then go back to your branch. Write the commit in the report. There is no download link: a big file on the public page
would replace the version Lucas's Mac installs.
**New in it since `418a4040f`:** old TVs that show flashbacks, six more chapters on Tidewell, better texts in every language; the opening and Verdance's bases look different, more bases on Rime and Anvil have a job of their own, Tidewell has
letters by boat, the music player has a wavy line, and the ending shows only the title and a slogan.
**Measure,** as last time: a very first start (rename `shader_cache`, `--save-dir=first_new`), a second and a third one, then the speed test (F9) on Low, Medium and
High, each after two real minutes of walking. Also: which quality does a new player get on this graphics chip, with no saved settings?
**Look** at the first ten minutes by hand. What looks wrong, flickers, floats or is black on Windows? Pictures of the worst five.
**Done when** the numbers stand beside the old ones at the top of the report, and it is pushed.

### 1. A timed first game, played like a new person (about 3 hours, may be split)

The hours we plan for Planet 1 rest on a guess: that a person needs 1.5 times as long as our test player. Only a real game can
check it. **Aim:** Verdance to 15% in 2.5 to 3 hours.
**Play:** build the newest `team/lead`, start a new game with an empty `--save-dir`, normal settings, no test flags apart from that, and
**not** the test player (tools/autoplay.gd). Play with keyboard and mouse as someone who has never seen it: read every hint, look around, walk
to things that look interesting, and use only what the game has told you. Do not use what you know from the code.
**Write down**, in minutes of play since New Game: the first robot, each new base, each chapter, and 15%. Also every moment
when you did not know what to do next, when nothing new had happened for five minutes, and when you wanted to stop.
If you stop in between, use Continue and note the minutes. If frames are so slow that walking takes longer, say how slow.
**Done when** the table is at the top of docs/PLAYTEST_REPORT.md with the commit. Half a game with honest numbers also helps.
**Then build:** pick the worst of those moments that lies in a free file, fix it on a branch and write its pull request text.

### 2. Finish the saves branch (1 hour)

The 48 test files, then the fixed game in two real windows on one profile. Push both results. See the answers above.

### 3. Loading time on Windows, measured and fixed (the biggest job)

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
Your draft was faster at 07:30 (33.8 s and 37.5 s) and is **not pushed yet**. Merge the newest `team/lead`, test, time it and push it first. Go on from there.

### 4. Frame rate on Windows, measured and fixed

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
The newest number for Low is 24.6. Nothing of this job is pushed yet: push the list of costs first.

### 5. The hover-sled and the boost, tried and fixed (2 hours)

Your four likely bugs from reading the code (E gets on the sled, a sled left in the air after a save, Lumi thrown far, the double tap that
survives the pause menu). Try each one in the game, then fix the real ones on `team/playtest-sled-bugs`, each with a test that failed before.
Then try to break it: double-tap while jumping, while a menu closes, with a full chest, and on the sled over water.

### 6. A Sled Post at the far bases

Your plan is in the report, so build it: `team/playtest-sled-post`. The player builds it at every far base, and it is never there after a
landing. Check Tidewell's raised decks. Test: build one, leave the sled far away, call it, save, continue, call it again.

### 7. Install it like a stranger (1 hour)

Take the zip, not the build folder. Unpack it with Explorer into Downloads, start it with a double click and write down every window that Windows
shows, with a picture. Then: started from inside the zip, from a folder with spaces and letters such as `Spiele ü 日本`, from a very long
path, and from a folder that syncs to the cloud. Does the security scan slow the first start? Where do saves go, and do
they survive a newer version in another folder? Do not turn off any protection of the laptop.
**Done when** docs/BUILDS.md's part about Windows is right word for word (fix it on a branch if it is not).

### 8. Windows, screens and scaling (2 hours)

Window, borderless and full screen, at 100, 125, 150 and 200% scaling in Windows, and at every resolution the screen offers.
Alt+Tab in and out ten times, the Windows key, minimize, drag to a second screen if there is one, lock the laptop, close the lid and open it again,
charger out and in, volume keys, headphones in and out. Does the picture stay sharp, the mouse stay in the window while playing and come free in menus, the
sound come back, and the game pause when it should? Put the laptop's settings back afterwards.
**Then fix** what is outside `ui/`, on `team/playtest-window`.

### 9. Controllers on Windows (1 hour)

With a real controller, by cable and by Bluetooth: start the game with it and without it, plug it in during play, pull it out during play, let it run
empty or switch it off. Are the right button pictures shown? Can you reach everything in the first 30 minutes without a mouse? If there is no
controller, write "no controller" and play the first 30 minutes with the keyboard alone, menus too.

### 10. Ochre on Windows, by hand (45 minutes)

`-- --fresh --save-dir=win_ochre --orbit --no-intro --open-planets --planet-start=ochre --orbit-planet=ochre`, on Low. Does it load, how long, what FPS? Then play:
walk, clean, build the first bin, workbench and robot, follow the goals, fly to a second base. Note where you got stuck, what was
unclear and what was fun, with a picture of the best and the worst place. Also check your own list "The four other planets, read before
landing": which of those points are real? Report only, a thread builds this planet.

### 11. Tidewell on Windows, by hand (45 minutes)

The same with `tidewell`. Also water: can Lumi cross it, does it look right, and what does it cost in FPS?

### 12. Rime on Windows, by hand (45 minutes)

The same with `rime`. Also at night: the northern lights, the lamps, and robots that get stuck on snow ridges.

### 13. Anvil on Windows, by hand (45 minutes)

The same with `anvil`. Also the lava and the lamps on Low: is it too dark to play anywhere?

### 14. An hour without stopping

Play for 60 minutes on Low with `--autoplay --no-intro`. Every ten minutes: FPS, memory, longest frame.
On an Intel MacBook the FPS fell from 30 to 13 in 40 minutes. Does it fall here? Is it heat (does a pause of five minutes bring
it back?), or does something grow (robots, junk, nodes, memory)? Fix it if the file is yours, else report it.

### 15. Quitting, forced closing and Continue

Ten times, each at another moment: on the loading screen, in the opening film, with the workbench open, while carrying a bale, on the sled, in a rocket
flight, while a robot is being built, seconds after buying something, with Alt+F4, and by ending the process in Task Manager.
Also: Windows shuts down with the game open. Continue each time. Is everything there: cubes, Parts,
robots, machines, place, goals? A lost save is the worst bug this game can have: report it at once.

### 16. A thousand robots

`tools/big_crews/run.sh 1000 OUT 240` (docs/TOOLS.md, "Big crews"), right after a restart of the laptop, when memory is free. Then the same crew with the map
open, then 300 and 3,000. FPS, slowest 1%, memory, how long saving takes, and whether Continue brings them all back. **The game's limits on robots wait for this result.**

### 17. First starts on the Light renderer

Godot 4.7.2 can lock up for good while it prepares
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

### 18. Windows in other languages (90 minutes)

Does the game start in the language Windows is set to? Go through German, Spanish, French, Japanese, Brazilian Portuguese and Simplified Chinese at 1280x720 and
at 1920x1080: title, Settings, pause menu, map, workbench, Bot Bay, Locker, Juno's tabs, goals, Codex, end card. Cut-off words, English in
another language, boxes for missing letters, buttons off the screen. Type an accented and a Japanese name where the game asks for one. Report only,
with pictures: a thread owns the screens.

### 19. The ending, by hand

From your own game of job 1 when it reaches 15%, without skipping: the film, the numbers, the title and slogan, the "Next: Ochre" card, and an hour of play after it.
Then fly to Ochre in the same save. Does it feel finished? What was missing?

### 20. Ochre to its end, by hand (one day)

A new save on Ochre as in job 10, normal pace, until its last chapter and its ending. Table of minutes like job 1: each base, each chapter, every time you were
stuck, bored or waiting, and the best moments. Fix the bugs that stop you, in any file. Text and design wishes go in the report.

### 21. Tidewell to its end, by hand (one day)

The same. It got the most new chapters and a mail boat, and nobody has played them by hand yet.

### 22. Rime and Anvil to their ends, by hand (two days)

The same, one after the other. At Anvil go on after base 16: that part of the story has never been played to its end.

### 23. The whole test suite on Windows (half a day, can run overnight)

`godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`, with nothing else running. Which tests fail on Windows and not on a Mac or in the
cloud? Look for paths, capital letters in file names, line ends and slow starts. Fix the game if it is a real bug, else the test.

### 24. Finish what the lead's helpers had to leave (two days)

Branches `team/wip-*`, saved in the middle of the work, nothing proven. Begin with `team/wip-hitches` (single long frames when a robot or machine is first built). Read
the whole difference to `team/lead`, throw out trial files, finish it, measure before and after on this laptop, run the tests, and look at pictures. Push the result
as `team/playtest-hitches`. Then the others, in the same way. If one looks wrong or has no clear aim, leave it and say why.

### 25. A game that stays smooth for hours

Take the save with the most bases and robots that you have by then. List the ten most expensive things per frame (job 4's tools), then fix them from the top. Lucas's
aim is that an ordinary laptop plays this game well, also after ten hours.

### When everything is done

Do job 0 again for the newest `team/lead`, then job 1 with a new game, then job 4 with the next cost on your list.
