# Pull request text: team/playtest-saves into team/lead (draft)

**Not finished: 48 more test files and the test with two real windows are still open.**

Requested by Lucas (job 6 of docs/PLAYTEST_TASKS.md).

**What was wrong**
- With the game open twice on one profile, the older window wrote its state over the newer save at its next focus loss or 60 s autosave. The write after that replaced the backup too, so the newer progress was gone. It happened in two real windows: 10,000 cubes were replaced by the other window's 1,000.
- A world with only its `.bak` left looked like an empty slot, and starting a new game there deleted the backup.

**What changed**
- Each game remembers which file (md5) it last read or wrote. If the slot or its profile is a different file by now, nothing is written over it. This game's progress goes to a copy beside it (`slot_N.save.other-<date>-<time>-<process>`, and the same for `profile.save`), and the player is asked "Keep this game" or "Open the other game". The one not chosen stays on disk as a copy.
- Either answer first writes this game's world and profile to their copies and does nothing without them (a full disk). "Keep this game" renames all the files or none: if one is held open by another program, everything goes back, the player reads why, and the question returns after 10 seconds.
- The question waits during a launch, a rocket flight, the credits and any paused screen. Quit and the window's close button ask too; a second close leaves.
- The save is looked at once more right before the renames, so a save that lands while this one is being written is not written over.
- "Open the other game" also closes the demo's end screen.
- No lock file and no new field in the save: a killed game locks nobody out, and old saves load as before.
- The title reads the profile again if another window changed it. Starting over on purpose still erases the world's copies.
- A slot with only a `.bak` or such a copy left gets the newest one back at the start and on the title, unless `erased.save` says it was erased on purpose.
- Four new texts in all six languages, added by hand because python is not on this laptop. Please run `tools/extract_strings.py --check`.

**How it was tested** (Windows, headless GUT, 1a8f5f46 with team/lead 845c0f41)
- New `tests/test_save_two_games.gd`, 25 tests. 10 of the first 13 failed on the code without the fix. The 11 added after a code review all failed on the code before that review. All 25 pass now.
- Save tests: test_save_two_games, test_save_damage, test_save_timing, test_close_request, test_profiles, test_pickup_resume, test_campaign_parts and test_l10n, 135 of 135 pass. test_bughunt_newer_tmp, test_bughunt_saves_known, test_save and test_save_tree, 14 of 14 pass.
- 48 more test files that use saves are queued, no result yet.

**UNTESTED**
- The fixed game in two real windows: queued, no result yet.
- The question with a controller, macOS, Steam Cloud, and a very large save.
- Known limits: no screen lists the copies, so an unchosen game can only be brought back by hand (docs/ARCHITECTURE.md says how). An older version of the game running beside this one still writes over its save. Two windows that write in the same few milliseconds share one temporary file name; that moment is not closed.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
