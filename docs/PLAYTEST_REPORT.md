# Playtest report: real Windows laptop

## For the next test on this laptop (lead, 22 December 2026)

Test `6c2371a52` or later. Same steps as below, plus:

1. **Set Low and High by hand** in Settings before each frame rate test. This copy already has saved settings, so the new automatic Low start for built-in graphics does not apply to it.
2. **Second start after a normal play:** play about five minutes, quit from the menu, start again, and time title and New Game or Continue to playable. The game now closes faster, and we need to know whether that makes the next start slower.
3. Write down: seconds of blank window, whether the first picture moves, any black or flashing picture in the first half minute, whether the last save is there after quitting, and how long quitting takes.

Worst problems first. "Played" means real keyboard and mouse on the real screen. Anything found by reading code or by a scripted run is marked.

**Tested:** `team/lead` at c57056c3, run from source with Godot 4.7.2 (debug build, not an exported game). An exported build may load differently: UNTESTED.

## Session 1, 22 December 2026

### The computer

| | |
|---|---|
| Laptop | Dell Pro 14 PC14250 |
| Processor | Intel Core 7 150U, 10 cores, 12 threads |
| Graphics | Intel(R) Graphics (built in), driver 32.0.101.7092, Vulkan, Forward+ |
| Memory | 16 GB, shared with the graphics chip |
| Screen | 1920x1200 at 60 Hz. The game ran in its default 1280x720 window |
| Disk | 512 GB NVMe SSD |
| System | Windows 11 Pro |

Things that make these numbers worse than a clean computer would show:
- Everyday office apps and security software were running. 0.4 to 3.6 GB of memory was free.
- The charger kept connecting and disconnecting, so some of the time was on battery.
- The project sits in a folder that syncs to the cloud.

### Launch times

| | First launch, High | Second launch, High | Third launch, Low |
|---|---|---|---|
| Window appears | 2.0 s | 2.5 s | not measured |
| Window blank and not responding until | about 78 s | about 73 s | about 67 s |
| Ready (start of film, or in play) | **406 s** | **162 s** | **122 s** |
| Longest single frame while loading | 18.8 s | 4.7 s | 4.1 s |
| Game memory | 8.0 GB | 7.4 GB | 3.7 GB |

The first import of the assets took 492 s. Players never see that step.

### Problems

**1. On the default setting the game runs at 8 to 13 FPS on this laptop.**
- Steps: new game on a laptop with built-in Intel graphics, change nothing, reach the start yard.
- Seen: High is picked. Start yard 10 to 12 FPS, town shots in the film 9 to 13 FPS, pause menu 8 to 14 FPS. Target is 60.
- Cause (read in code): `QualityDetect.first_run_quality()` always returns High unless the graphics chip is marked "weak", and built-in chips are not. This follows the owner's 15 November choice of High as default. `pick()` itself chooses Low for this chip. The later speed check that would step the quality down is saved as already done (`quality_probe_done=true`).
- docs/PERFORMANCE.md still says built-in graphics start on Low.

![Start yard on High](playtest/s1_yard_high.jpg)

**2. Low is far below 60 FPS too.**
- Steps: Settings, Quality preset, Low, restart the game, walk into the street.
- Seen: 13 to 17 FPS in the yard and street, 12 to 17 FPS beside big trash piles, 6 to 13 while they were cleared. One stall to 2 FPS on first walking into the street.
- The game's own work each frame looks like the biggest cost, more than drawing. See "Where the time goes on Low".
- One suspect (read in code): physics runs 120 times a second (`project.godot`), so at 16 FPS every frame has to do about 7 physics steps. Low does not reduce this.

![Beside a pile on Low](playtest/s1_pile_low.jpg)

**3. The late game with 26 robots averages 6 to 7 FPS, on High and on Low.**
- Steps: `--fresh --orbit --no-intro --quality=0 --bench --bench-late --bench-scale=0.6`.
- Seen: 7 FPS average, 1 FPS in the slowest 1%, one frame of 3.4 s while boosting down the street. Details under Speed test.

**4. The first launch takes almost 7 minutes, and nothing explains why.**
- Steps: delete the game's user folder, start the game.
- Seen: about 78 s of blank window that Windows calls "not responding", then a loading screen that stays on "Setting the scene" for minutes.
- `ShaderPreheat.first_time` exists so the loading screen can say this is a one-time step, but nothing reads it.
- The blank window came back on every launch, so it is not only first-time shader work. Four more timed launches on Low, with about 4 GB of memory free:

| Launch | Project folder | Loading screen starts | Ready | Not responding |
|---|---|---|---|---|
| 1 | synced | 63.9 s | 107.4 s | 62.6 s |
| 2 | copy outside the synced folder | 59.5 s | 102.4 s | 57.8 s |
| 3 | copy outside the synced folder | 58.1 s | 101.6 s | 56.3 s |
| 4 | synced | 62.7 s | 105.5 s | 60.6 s |

- So cloud syncing is not the main cause. It costs about 5 s at most.
- The minute passes before the game's own startup scripts begin (log and save-folder times). The processor is busy then. The best guess is loading the autoload scripts and everything they pull in. To check: launch with `--verbose` and time the lines.
- A loading message cannot cover this part, because the loading screen does not exist yet. An exported build may be faster: UNTESTED.

![Loading screen at 37% after 220 s](playtest/s1_first_load_37pct.jpg)

**5. After loading "finished", the opening film froze on black for 147 seconds.**
- Steps: first launch on High with about 0.5 GB of memory free.
- Seen: one frame took 131 s. Clicking Resume later froze the game for another 45 s.
- The game held 8 GB and Windows was swapping memory to disk (about 10,000 pages a second), so low memory is the likely cause. A 16 GB computer with normal apps open is a common setup.

![Black screen](playtest/s1_black_freeze.jpg)

**6. Closing the game takes 35 to 97 seconds on High.**
- Steps: play on High, close the window.
- Seen: 97 s with memory nearly full, 35 s the second time. The window stays up, not responding.

**7. Quick taps are lost at low frame rates.**
- Steps: Settings, Controls, Scoop button, Toggle. At about 15 FPS, tap the scoop button very quickly.
- Seen: instant taps of X and left click did nothing several times. A press of 0.15 s or longer worked.
- Cause (read in code): `sphere_input.gd` `_update_scoop()` looks at whether the button is down now, so a press and release inside one frame is never seen. My taps were machine-fast; a person's quick tap can also be shorter than a 65 to 100 ms frame.

**8. Mouse clicks in Settings often do nothing.** Cause unknown.
- Steps: pause, Settings, click the Quality preset value.
- Seen: several clicks on Quality preset, Scoop button, More settings and one tab were ignored, some of them slow and deliberate. Other clicks in the same menu worked. The keyboard always worked. Please check by hand: my clicks were automated.

![Settings ignoring clicks](playtest/s1_settings_click.jpg)

**9. Clicking the left arrow of a setting goes forward.** Read in code, NOT confirmed in play.
- `settings_panel.gd` `_cycler()`: any mouse click steps by +1, wherever it lands. Clicking "‹" on High would give Ultra.

**10. A confusing workbench message.**
- Steps: stand in the start yard about 4 m from the workbench, press Tab.
- Seen: "Upgrades need a workbench. Head back to the base." Lumi is already at the base. "Move closer to the workbench" would be clearer.

![Workbench message](playtest/s1_bench_message.jpg)

**11. The meteors in the opening film look unfinished.**
- Steps: watch the opening film to the meteor shot.
- Seen: plain white balls with flat, straight streaks, next to a detailed ship.

![Meteors](playtest/s1_film_meteors.jpg)

**12. Test trap: the title screen wipes a save opened with `--save-dir`.** Players are not affected.
- Steps: play with `--save-dir=NAME`, quit, start again with `--menu --save-dir=NAME`, wait on the title for two minutes, close.
- Seen: a save with 26 minutes played and 2.94K cubes became an empty new game. The backup was overwritten too.
- Cause (read in code): the title turns saving off with `SaveManager.enabled = false`, but `save_game()` still saves whenever `--save-dir` is set. The 60 s autosave then writes the title's blank state.
- Normal play has no `--save-dir`, so by code the title does not save. Not timed in a normal run.
**13. The camera can end up against a building, looking straight down.** Seen once, after a test tool placed Lumi there.
- Steps: the command under Big trash piles, appliances heap. A wall fills the lower half of the screen and Lumi is hidden near the top.
- NOT confirmed by walking there.

![Camera against a wall](playtest/s1_camera_wall.jpg)

**14. The small text in the credits is hard to read at 1280x720.** Picture under Ending film.

### What worked
Played by hand: the film's subtitles, pausing when the window loses focus, repairing the workbench, picking up trash, the first Part, emptying the bin (35 cubes), buying Chest Size 1, saving and continuing after two restarts. The tutorial text changed itself to match the toggle scoop setting.

### Speed test
The game's own test (`--bench --bench-scale=0.6`), 1280x720, one run of about 41 s each. The charger was connected in about two thirds of the checks, so treat these as rough.

| Frames a second | Low | Low, late game (26 robots) | High | High, late game (26 robots) |
|---|---|---|---|---|
| **Average** | **16** | **7** | **9** | **6** |
| Slowest 1% | 5 | 1 | 1 | 1 |
| Longest frame | 432 ms | 3,353 ms | 1,421 ms | 2,641 ms |
| Standing in the yard | 16 | 7 | 11 | 4 |
| Walking in the yard | 15 | 6 | 11 | 6 |
| Boosting down the main street | 13 | 5 | 8 | 7 |
| Looking over the lake | 17 | 7 | 11 | 4 |
| Scooping | 17 | 9 | 7 | 8 |
| Opening the map | 19 | 6 | 7 | 6 |

- The late game is set up in memory by the test (126 grown hexes, 26 robots). Nobody played up to it.
- In the late-game runs Lumi moved only 7 m (Low) and 12 m (High) and scooped nothing, against 80 m and 13 pieces in the normal run, so its route did not play out properly.
- Both late-game runs also logged a script error: `Resumed function '_beat_memory()' after await, but class instance is gone` at `story/core_charge.gd:348`.

### Where the time goes on Low
Measured with `--perf-split` (Lumi standing still, vsync off) and `--bench --bench-scale=0.6`. One run each, in a separate copy of the project. Only the physics rate was changed there, from 120 to 60 steps a second.

| | 120 steps (as shipped) | 60 steps |
|---|---|---|
| Frame time, running normally (three readings) | 63, 45, 42 ms | 37, 23, 41 ms |
| Frame time, game paused, same picture | 19 ms | 19 ms |
| Frame time, no 3D drawn | 29 ms | 11 ms |
| Speed test average | 17 FPS | 20 FPS |

- At the shipped rate, pausing cuts the frame time by more than half, so scripts and physics cost more than drawing the scene.
- Even paused, 19 ms is slower than the 16.7 ms that 60 FPS needs.
- Halving the physics rate helped a little. It would not reach 60 FPS alone, and how the game feels at 60 steps was not checked.
- Readings of the same scene differ by up to 20 ms, and the charger was connected in only about half of the checks. Treat small differences as noise.

### Big trash piles
Command: `--fresh --orbit --no-intro --quality=0 --save-dir=piles --pile-shots=FOLDER --pile-clear --perf`. The game's own tool places Lumi beside the largest nearby heap of each kind. One reading each, on Low.

| Heap | Pieces | FPS |
|---|---|---|
| Street | 119 | 12 |
| Bags | 45 | 16 |
| Scrap | 51 | 12 |
| Tires | 42 | 14 |
| Appliances | 43 | 17 |
| Landfill (biggest) | 164 | 17 |

While the tool cleared the heaps, 3-second readings were 5.7 to 12.9 FPS. It also saves pictures then, which slows the game, so real play may be faster.

![Landfill heap on Low](playtest/s1_landfill_low.jpg)

### First robot (scripted run)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=walkfull --walk-opening --walk-opening-full --perf`, normal speed, on the real screen.
- It drives the game with simulated key and mouse input and earns every price. Nobody played this part by hand.
- Result: PASS. The first robot rolled out after 10.7 game minutes, about 14 minutes with loading.
- Frame rate on Low: 15.1 FPS average, lowest 3-second reading 5.4.
- 16 of its 20 bales were overfull and 4 were Perfect. The script does not aim for Perfect here, so this does not show what a person would get.

### First robot again, at double speed (scripted run)
- Command: the same walk with `--walk-opening-crew --time-scale=2`, new save `walkcrew`.
- Result: FAIL, exit 1, so it never went on to the two-cleaner crew or the bridge. The first robot was still built, after 10.6 game minutes. Average 9 FPS.
- Two checks failed: the workbench prompt text was empty when Lumi stood at the bench, and the use button did not pick up a bale ("bale none m away").
- The prompt failure did not come back at normal speed. The bale failure did: see the next run.

### Two cleaners and the first hauler (scripted run, normal speed)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=walkcrew1x --walk-opening --walk-opening-full --walk-opening-crew --perf`.
- Result: FAIL after 36 minutes. The second cleaner was built after 16.3 game minutes. The hauler (Haul Bug) was not, so the paid route to the bridge never started.
- Average 13.6 FPS on Low, lowest 3-second reading 7.8.
- First failure: a new bale disappeared about two seconds after it was pressed, before the script could pick it up. This was near the yard at (-6.5, 2.5). It also happened in the double-speed run.
- Not a lost bale: in the double-speed run the count right after this step was 9 made and 9 sold. By code, a loose bale touching the scale plate is sold and paid at once. The script did not expect that. The normal-speed run looks the same, but its save was wiped by problem 12, so that one is not proven.
- Worth a fix in `tools/walk_opening.gd` so the walk does not fail at random.
- The other three failures follow from it: the script went to buy the hauler with 38 of the 40 Parts it costs.

### Bridge (scripted run, normal speed)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=bridge --walk-bellford --perf`.
- Result: PASS, exit 0, no logged errors.
- Shown: the broken bridge holds Lumi back, the repair is refused when one Part short, E repairs it for the exact price, and Lumi walks over to the east bank. The repair is in the save data; reloading it was not tested.
- Shortcuts: a new save, with the cleaning and the Parts given by the test and Lumi placed at the start points. Nobody earned their way to the bridge.
- About 17 FPS on Low, from only 8 readings.

### Later bases: Garden Row and Gantry Works (scripted run, normal speed)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=stations --walk-stations --perf`.
- Result: ALL PASS, exit 0, 9.3 minutes, no logged errors.
- At each base Lumi landed, the Workbench, Locker and Bot Bay were built, and two Scoopies and a Haul Bug were made. In 150 s each crew worked 2 hexes and earned 14 cubes.
- Shortcuts: home crew and money given by the test. Nobody earned their way there.
- 13.8 FPS average on Low, lowest 3-second reading 8.1.
- The other later bases: UNTESTED.

### Title screen
- Command: `--menu --save-dir=walkcrew1x --perf`. It came up and looks finished, with Continue showing the save's planet, time and cubes.
- Mostly 37 to 48 FPS. The menu buttons, Continue included, were NOT tested.

![Title screen](playtest/s1_title.jpg)

### Ending walk (scripted run, normal speed)
- Command: `--orbit --no-intro --quality=0 --save-dir=walkend2 --close-planets --walk-travel --perf --fresh --walk-travel-ending`.
- Result: the whole ending played. With six stations awake the goal turned to "Go home", standing by the signal tower started the film, its 6 lines were said, the credits rolled and were skipped with a key, the controls came back, and it did not play twice.
- One check failed, so the run exits 1: "nothing said about 'fuel'". It looks like a false alarm. The only logged line with that word is the Fairground's own wake line, "Forty summers on one fuel cell" (`data/planets.json`). The check wants no talk of fuel for leaving.
- Shortcuts: the six stations were woken by the test, and `--close-planets` picks the one-planet version. The default version has the later planets open and its ending comes at 15% clean: reaching that one is UNTESTED.
- Average 8.5 FPS on Low, from 21 readings.
- An earlier try without `--close-planets` never reached the ending. That was the wrong setting for this test, not a game bug.
- Loading the save made after the ending (`--walk-travel-end`): the ending did not come back, the goals went on and Lumi could move. The save holds all six stations and marks the ending as done. The run still exits 1, because one check wants a level 5 drive and 15% clean, which this version of the ending does not give. That check needs updating.
### Ending film (played directly by the game's own option)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=film --verdance-ending=4 --ending-shots=user://gf_shots/film --perf`.
- Result: the film, stats, credits and "Next: Ochre" card all came up, and the game went on afterwards. Exit 0, no logged errors.
- The space shots mostly ran at 38 to 43 FPS on Low. Town shots were mostly 19 to 26. One cut to space gave a 5.8 FPS reading and a frame of about 3 s.
- The credits' small text is hard to read at 1280x720.
- It started from an empty save, so the zeros in the stats and the unchanged "after" yard are expected.
- NOT tested: reaching the ending from a real save at 15% clean.

![Ending film, step by step](playtest/s1_ending_film_sheet.jpg)

### Not tested yet
- Reaching the bridge, later bases, late game or ending by playing. All were set up by test tools.
- The other later bases.
- Title screen buttons, controller, sound, full screen, an exported build.

### Where this session stopped
Next session, in order:
1. Get the earned run past the first hauler, then on to the bridge.
2. Click through the title screen, and try the `‹` arrow in Settings.
3. Find what fills the first minute of a launch, with `--verbose`.
