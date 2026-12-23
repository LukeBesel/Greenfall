# Playtest jobs for the Windows laptop

From the lead to the playtester. Pull `team/lead`, work from the top, and write results in
`docs/PLAYTEST_REPORT.md` on `team/playtest`, worst problems first, with the commit you tested.
Commit and push after each job. Never push to `main` or a `claude/` branch.

**Test:** the newest `team/lead`, `966cd5704` or later (not `0ac4bfeb0`: E at the workbench could open the radio). If a newer one appears while you are in a
job, finish the job first.
**Before you time anything:** plug the laptop in, close other programs, and say what was still open.
Use `--no-intro` in every job except 4.

0. **The real Windows build.** Nobody has started one yet. Make it with `tools/make_builds.sh GODOT
   OUT_FOLDER` (Git Bash; it needs Godot 4.7.2, its export templates and 10 GB free; if the script
   does not run there, export the "Windows Desktop" preset from Godot and say what went wrong). Start
   `Greenfall.exe` with no options, then once with `-- --no-intro --quality=0`. Report: does it open,
   seconds to the first picture, to the title and from New Game to playing, for the first and the
   second start, FPS on Low after a minute of play, and any Windows warning. docs/BUILDS.md has the
   start steps; say where it is wrong.
1. **Ten starts.** Versions before `9ad22c418` could stand still for good on the loading screen. Start
   the game ten times with `--fresh --orbit --no-intro` and count the starts that never get past the
   loading screen (give each five minutes). For one that stands still, note the processor use in Task
   Manager and keep the log. This count is the most important number of the session.
   For three of the starts, close the game fully between them. For each: seconds to the title, and seconds
   from New Game to playing. Note any black, white or flashing picture. Delete no caches first: the
   first start of a new version is the slow one players meet, so say which start was which.
2. **Closing.** Start a new game and close the window after 20 seconds of play. Time how long it
   takes to go. Do it again after 5 minutes. Each time, start again and press Continue: is
   everything where it was?
3. **Speed at 1920x1080.** Four runs, with average FPS, slowest 1%, longest frame and memory used:
   `--fresh --orbit --no-intro --quality=0 --bench`, the same with `--quality=2`, and both again
   with `--bench-late` added.
4. **The opening film, once, on Low.** Note every place where it stops, with the second and how long.
5. **Play Planet 1 from the start** with keyboard and mouse, on Low. Play past the crash at Gantry
   Works and the repair of the rocket. Report anything that blocks you, confuses you or looks wrong,
   with a picture.

What changed since your last session: the loading screen no longer freezes for good, the title keeps
only Continue, Profiles, Settings and Quit, the Museum can be built, robots further away are lighter,
the money shows the grey and blue cube and the red gear, the start picks graphics more carefully, loading is shorter,
the film draws its shots once behind the loading screen, closing no longer waits for compiling
shaders, flights cost a few cubes, and the wrecked rocket stays down until it is repaired.
