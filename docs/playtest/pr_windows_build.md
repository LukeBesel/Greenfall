# Pull request text: team/playtest-windows-build into team/lead

Title: Make and check the Windows build on Windows with one command

Requested by Lucas (docs/PLAYTEST_TASKS.md, job 1).

**What was wrong.** `tools/make_builds.sh` stopped on Windows after 13 minutes with `ditto: command not found`. It made the Mac app first, and Git Bash there has no `ditto` and no `zip`. docs/BUILDS.md did not say that a Mac was needed.

**What changed.**
- In Git Bash on Windows, `tools/make_builds.sh` makes the Windows game only. It exports, zips with PowerShell's `Compress-Archive`, unpacks the zip into `OUT_FOLDER/unpacked`, compares both files with the export and starts the real `Greenfall.exe` from there. The zip stays whole (no parts), and the unpacked game stays, ready to play.
- `tools/check_export.sh` has a Windows way too: it exports and starts the Windows game. `GAME=folder` checks a game that is already unpacked. The game gets its own user folder through `APPDATA`, so saves and settings are not touched.
- On Windows the game gets 60 s to be ready instead of 20 s, because it loads for 35 to 47 s on the 16 GB laptop.
- The Mac way takes the same steps as before.
- docs/BUILDS.md says what each system makes and how. One line in docs/TOOLS.md follows.

**How it was tested.**
- The whole command on the Windows laptop at ec70c754 passed: exit code 0, ready in 32,886 ms, no script errors, 15 min 13 s in all. Zip size: 707,471,527 bytes.
- An earlier whole run failed at the start check, because the game quit after 20 s before it was ready. That is why the time changed.
- Stand-in games on Windows: a good one passes. A script error, exit code 3, never ready and a missing game each fail.
- Mac way: the old and new scripts, run with stand-ins for Godot, `ditto` and `zip`, made the same calls and the same output.

**UNTESTED.**
- Neither script was run on a real Mac after the change.
- The unpacked game was started without a window only. Nobody played this build by hand.
- `check_export.sh` alone on Windows, with its own export (without `GAME=`), was not run.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
