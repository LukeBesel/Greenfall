# Playtest report: real Windows laptop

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
- Seen: 13 to 17 FPS in the yard and street, about 15 FPS beside a trash pile. One stall to 2 FPS on first walking into the street.
- On Low the graphics chip was only 47 to 67% busy, so the limit there looks like the processor side of the game.

![Beside a pile on Low](playtest/s1_pile_low.jpg)

**3. The late game with 26 robots averages 7 FPS, even on Low.**
- Steps: `--fresh --orbit --no-intro --quality=0 --bench --bench-late --bench-scale=0.6`.
- Seen: 7 FPS average, 1 FPS in the slowest 1%, one frame of 3.4 s while boosting down the street. Details under Speed test.

**4. The first launch takes almost 7 minutes, and nothing explains why.**
- Steps: delete the game's user folder, start the game.
- Seen: about 78 s of blank window that Windows calls "not responding", then a loading screen that stays on "Setting the scene" for minutes.
- `ShaderPreheat.first_time` exists so the loading screen can say this is a one-time step, but nothing reads it.
- The blank window came back on every launch, so it is not only first-time shader work.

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

### What worked
Played by hand: the film's subtitles, pausing when the window loses focus, repairing the workbench, picking up trash, the first Part, emptying the bin (35 cubes), buying Chest Size 1, saving and continuing after two restarts. The tutorial text changed itself to match the toggle scoop setting.

### Speed test
The game's own test (`--bench --bench-scale=0.6`), 1280x720, one run of about 41 s each. The charger was connected in about two thirds of the checks, so treat these as rough.

| Frames a second | Low | Low, late game (26 robots) | High |
|---|---|---|---|
| **Average** | **16** | **7** | **9** |
| Slowest 1% | 5 | 1 | 1 |
| Longest frame | 432 ms | 3,353 ms | 1,421 ms |
| Standing in the yard | 16 | 7 | 11 |
| Walking in the yard | 15 | 6 | 11 |
| Boosting down the main street | 13 | 5 | 8 |
| Looking over the lake | 17 | 7 | 11 |
| Scooping | 17 | 9 | 7 |
| Opening the map | 19 | 6 | 7 |

- The late game is set up in memory by the test (126 grown hexes, 26 robots). Nobody played up to it.
- In the late-game run Lumi moved only 7 m and scooped nothing, against 80 m and 13 pieces in the normal run, so its route did not play out properly.
- The late-game run also logged a script error: `Resumed function '_beat_memory()' after await, but class instance is gone` at `story/core_charge.gd:348`.
- Big trash piles: about 15 FPS on Low, read from the log while playing beside one. No separate test yet.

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
- Neither failed in the normal-speed run, so the fast-forward at 9 FPS may be the cause. Not confirmed: a repeat at normal speed is needed.

### Ending walk (scripted run)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=walkend --walk-travel --walk-travel-ending --walk-travel-shots=user://gf_shots/ending`.
- Result: FAIL. The ending never started and I stopped the run at 20 minutes.
- The walk wakes the six stations and expects the ending. The game asked for "Clean 10% of base areas" at 1.76%. `story/ending_watch.gd` says the ending is owed at 15% clean. The walk also expects `Homeward.ends_here()`, the version where the later planets are closed (`--close-planets`). It was run without that flag, so this failure is not evidence of a broken ending. With the flag: UNTESTED.
- Average 11.5 FPS on Low, with one 3-second reading of 0.26 FPS.
- The follow-up run (`--walk-travel-end`) also failed, but it had no finished ending to load, so it says nothing about saving after the ending.

![Where the ending walk stuck](playtest/s1_ending_walk_stuck.jpg)

### Ending film (played directly by the game's own option)
- Command: `--fresh --orbit --no-intro --quality=0 --save-dir=film --verdance-ending=4 --ending-shots=user://gf_shots/film --perf`.
- Result: the film, stats, credits and "Next: Ochre" card all came up, and the game went on afterwards. Exit 0, no logged errors.
- The space shots mostly ran at 38 to 43 FPS on Low. Town shots were mostly 19 to 26. One cut to space gave a 5.8 FPS reading and a frame of about 3 s.
- The credits' small text is hard to read at 1280x720.
- It started from an empty save, so the zeros in the stats and the unchanged "after" yard are expected.
- NOT tested: reaching the ending from a real save at 15% clean.

![Ending film, step by step](playtest/s1_ending_film_sheet.jpg)
### Not tested yet
Bridge, later bases, ending, a real late game reached by playing, title screen, controller, sound, full screen, an exported build.

### Where this session stopped
Next: play from the first upgrade to the first robot, then the bridge, later bases and the ending.
