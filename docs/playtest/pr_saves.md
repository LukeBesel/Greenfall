# Pull request text: team/playtest-saves into team/lead (draft)

**Not ready: a code review found two things that must be fixed first (see docs/PLAYTEST_REPORT.md).**

Title: Two games on one save no longer write over each other; a lone backup is the save again

Requested by Lucas (docs/PLAYTEST_TASKS.md, job 6).

**What was wrong**
- With the game open twice on one profile, the older window wrote its state over the newer save at its next focus loss or 60 s autosave. The write after that replaced the backup too, so the newer progress was gone.
- A world with only its `.bak` left looked like an empty slot, and starting a new game there deleted the backup.

**What changed**
- Each game remembers which file (md5) it last read or wrote. If the slot or its profile is a different file by now, nothing is written over it: this game's progress goes to `slot_N.save.other` / `profile.save.other`, and the player is asked "Keep this game" or "Open the other game". The one not chosen stays as a copy. The first close request or Quit asks too; a second close request leaves.
- No lock file and no new field in the save: a killed game locks nobody out, and old saves load as before.
- The title reads the profile again if another window changed it. Starting over on purpose still erases the copies of the worlds.
- A lone `.bak` becomes the save again at the start and on the title, unless `erased.save` says that game was erased on purpose.
- A save file damaged while playing no longer pushes out the good backup.
- Three new texts in all six languages, added by hand because python is not on this laptop. Please run `tools/extract_strings.py --check`.

**How it was tested**
- New `tests/test_save_two_games.gd`: 10 of its first 13 tests failed before the fix; all 14 pass now.
- On this branch with team/lead `c93c7528`: 124 of 124 tests pass in test_save_two_games, test_save_damage, test_save_timing, test_close_request, test_profiles, test_pickup_resume, test_campaign_parts and test_l10n. test_bughunt_newer_tmp, test_bughunt_saves_known, test_save and test_save_tree pass too (14 of 14).
- Two real windows of the unfixed game with `--save-dir`: the loss happened.

**UNTESTED**
- The fixed game in two real windows, and the question on a real screen or with a controller.
- test_old_saves (stopped by a time limit) and 47 other test files that mention the save code. They are in the queue on the laptop.
- macOS, real Steam Cloud, and a very large late-game save.

**Known limit**
- No screen lists the `.other` copies; docs/ARCHITECTURE.md says how to bring one back by hand.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
