# Pull request text: team/playtest-saves

**IN PROGRESS, do not merge yet.** The branch was merged with team/lead 4d873be9 on 23 December, and no test has run on that
merged state. Every result below is from 1a8f5f46 (team/lead 845c0f41), before that merge.

---

Requested by Lucas (job 6 of docs/PLAYTEST_TASKS.md).

**What was wrong**
- With the game open twice on one profile, the older window wrote its state over the newer save at its next focus loss or 60 s autosave. The write after that replaced the backup too, so the newer progress was gone. It happened in two real windows: 10,000 cubes were replaced by the other window's 1,000.
- A world with only its `.bak` left looked like an empty slot, and starting a new game there deleted the backup. team/lead has fixed this too since; see below.

**What changed**
- Each game remembers which file (md5) it last read or wrote. If the slot or its profile is a different file by now, nothing is written over it. This game's progress goes to a copy beside it (`slot_N.save.other-<date>-<time>-<process>`, and the same for `profile.save`), and the player is asked "Keep this game" or "Open the other game". The one not chosen stays on disk as a copy.
- Either answer first writes this game's world and profile to their copies and does nothing without them (a full disk). "Keep this game" renames all the files or none: if one is held open by another program, everything goes back, the player reads why, and the question returns after 10 seconds.
- The question waits during a launch, a rocket flight, the credits and any paused screen. Quit and the window's close button ask too; a second close leaves.
- The save is looked at once more right before the renames, so a save that lands while this one is being written is not written over.
- "Open the other game" also closes the demo's end screen.
- No lock file and no new field in the save: a killed game locks nobody out, and old saves load as before.
- The title reads the profile again if another window changed it. Starting over on purpose still erases the world's copies.
- One repair for a world whose own file is gone: team/lead's `restore_missing()` stays, with its message to the player. It now puts back the newest of the `.bak` and the side copies, and it also runs on the title. `erased.save` still decides whether that game was erased on purpose. The branch's own second repair is gone.
- Four new texts in all six languages, added by hand because python is not on this laptop. Please run `tools/extract_strings.py --check`.

**How it was tested** (Windows, headless GUT, 1a8f5f46, before the merge with 4d873be9)
- New `tests/test_save_two_games.gd`, 25 tests. 10 of the first 13 failed on the code without the fix. The 11 added after a code review all failed on the code before that review. All 25 passed.
- Passed: save_two_games 25, save_damage, save_timing, close_request, profiles, pickup_resume, campaign_parts and l10n (135 of 135 together); bughunt_newer_tmp, bughunt_saves_known, save and save_tree (14 of 14 together); steam 16/16, flat_import 6/6, cradle_mode 15/15, profile_rewards 10/10, orbit_save 5/5, garden_save 8/8, homeward 42/42, remote_progress 37/37, events_save 3/3, orbit_migrate 3/3, crew_ride 25/25.
- Failed: old_saves, 7 of 8. The one failure (`test_version_1_flat`) is an engine message about an imported model (dirty_football, "invalid UID"), counted by GUT as an error; no check of a save failed. On team/lead's own code (845c0f41) in the same working copy, the same test fails with the same message. That run was then cut off by the time limit, so team/lead has no result for the other seven tests.
- Cut off by the time limit: the new import of that model, and the run of old_saves on this branch after it. Neither gave a result.

**UNTESTED**
- Everything on the state merged with 4d873be9.
- 36 more test files that use saves: queued, not run.
- The fixed game in two real windows: the laptop's screen was locked, so it was not started.
- The question with a controller, macOS, Steam Cloud, and a very large save.
- Known limits: no screen lists the copies, so an unchosen game can only be brought back by hand (docs/ARCHITECTURE.md says how). An older version of the game running beside this one still writes over its save. Two windows that write in the same few milliseconds share one temporary file name; that moment is not closed.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
