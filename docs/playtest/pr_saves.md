# Pull request text: team/playtest-saves

**IN PROGRESS, do not merge yet.** The branch is merged with team/lead f4181369. On that state (cd5af7af0) nearly every test that writes a save failed on Windows, 0 of 25 in test_save_two_games:
since c4f8c5804 on team/lead, `write_dict()` still held the new file open when it renamed it, and Windows refuses that. team/lead has the same fault without this branch. All results of cd5af7af0 that need a save are void.
The line `back.close()` before the renames is in this branch now, the same line as in team/playtest-fix-save-windows. The tests are queued again; the numbers below are from the states before that merge, named with their commit.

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

**How it was tested** (Windows, headless GUT)
- New `tests/test_save_two_games.gd`, 25 tests. 10 of the first 13 failed on the code without the fix. The 11 added after a code review all failed on the code before that review.
- On ded14347 (merged with team/lead 4d873be9): the save tests, 173 of 173 in 14 files: save_two_games 25, bughunt_saves_launch 8 (team/lead's own test for `restore_missing()` is in it), save_damage 15, save_timing 2, close_request 4, profiles 25, pickup_resume 14, campaign_parts 39, l10n 11, bughunt_newer_tmp 2, bughunt_saves_known 4, save 4, save_tree 4, steam 16.
- On ded14347, other files that passed whole: beat 16, bloom_closed_release 2, bughunt_beetle_pay 5, bughunt_codex_text 4, bughunt_decor_lumi 1, bughunt_decor_sled 2, bughunt_ending_mouse 5, bughunt_garden_mode 8, bughunt_keys 16.
- On 1a8f5f46, before that merge: flat_import 6/6, cradle_mode 15/15, profile_rewards 10/10, orbit_save 5/5, garden_save 8/8, homeward 42/42, remote_progress 37/37, events_save 3/3, orbit_migrate 3/3, crew_ride 25/25.

**Failed, not explained for certain yet** (ded14347). These runs used the shared user folder of the laptop, so a setting left behind by an earlier test is possible too; the queued runs have a folder of their own.
- bughunt_ending_play 4 of 8 and bughunt_decor_spots 1 of 2. The laptop slept during that run: single frames took 9 and 35 minutes. Both files wait by the clock and play with saving switched off. They have not run on team/lead's code yet, so it is not proven that the sleep is the cause.
- bughunt_decor_robots 5 of 6: an engine message about an imported model (old_drill_press, "invalid UID"), counted by GUT as an error.
- old_saves 7 of 8 on 1a8f5f46 (`test_version_1_flat`): the same kind of message about another model (dirty_football). On team/lead's own code (845c0f41) in the same working copy the same test fails with the same message; the time limit then cut that run off.

**UNTESTED**
- 6 of the other files that use saves were cut off or not reached (bughunt_levels_crew, bughunt_loader_fail, bughunt_telescope_open, cine_keys, climate_upgrades, core_beat_overlay), and 18 more are queued. None of these, and not old_saves, has a result on the merged state.
- The fixed game in two real windows: the laptop's screen was locked, so it was not started. It will be done by hand.
- The question with a controller, macOS, Steam Cloud, and a very large save.
- Known limits: no screen lists the copies, so an unchosen game can only be brought back by hand (docs/ARCHITECTURE.md says how). An older version of the game running beside this one still writes over its save. Two windows that write in the same few milliseconds share one temporary file name; that moment is not closed.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
