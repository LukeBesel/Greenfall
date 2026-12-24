# Pull request text: team/playtest-saves

The queued tests are through and passed. Still to do by hand: the fixed game in two real windows, see UNTESTED.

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

**How it was tested** (Windows, headless GUT; on 4f152d44b with a user folder of its own for each run)
- New `tests/test_save_two_games.gd`, 25 tests. 10 of the first 13 failed on the code without the fix. The 11 added after a code review all failed on the code before that review.
- On 4f152d44b (merged with team/lead f4181369): the save tests, 206 of 206 in 19 files, 232 seconds: save_two_games 25, bughunt_newer_tmp 2, bughunt_saves_known 4, bughunt_saves_launch 8, campaign_parts 39, close_request 4, cloud_versions 9, l10n 11, pickup_resume 14, profile_echo 5, profile_page 3, profile_rewards 10, profiles 25, save 4, save_damage 15, save_sum 6, save_timing 2, save_tree 4, steam 16.
- On 4f152d44b, others that use saves: old_saves 8 of 8 (250 s), bughunt_telescope_open 2 (32 s), cine_keys 4 (49 s), climate_upgrades 5 (8 s), core_beat_overlay 3 (27 s), bughunt_decor_robots 6 (52 s), bughunt_levels_crew 4 (24 s), bughunt_loader_fail 2 (1 s), bughunt_decor_spots 2 (81 s), bughunt_ending_play 8 (285 s). All passed; with the save tests that is 250 of 250 in 29 files.
- Only on states before that merge: beat 16, bloom_closed_release 2, bughunt_beetle_pay 5, bughunt_codex_text 4, bughunt_decor_lumi 1, bughunt_decor_sled 2, bughunt_ending_mouse 5, bughunt_garden_mode 8, bughunt_keys 16 (ded14347); flat_import 6, cradle_mode 15, orbit_save 5, garden_save 8, homeward 42, remote_progress 37, events_save 3, orbit_migrate 3, crew_ride 25 (1a8f5f46). All passed.
- Between them, on cd5af7af0, nearly every test that writes a save failed on Windows: since c4f8c5804 on team/lead `write_dict()` held the new file open while renaming it. See the next point.
- The line `back.close()` in `write_dict()` is in this branch only so that its tests can run on Windows. team/lead gets its own fix for that fault; where the two meet, team/lead's goes first and this line can go.

**Failed before, explained now**
- bughunt_decor_spots 1 of 2 and bughunt_decor_robots 5 of 6: GUT counts an engine message as an error. An imported model (old_drill_press) in the laptop's working copy asked for a texture id that is nowhere in the repo, probably left by an import that was cut off. With the model imported again decor_spots passes; decor_robots had passed before that already. old_saves 7 of 8 was the same kind of message about another model (dirty_football), and team/lead's own code failed there in the same way.
- bughunt_ending_play 4 of 8, and a base without its decor in bughunt_decor_spots: one run during which the laptop slept (single frames of 9 and 35 minutes). Neither came back with the laptop awake.

**UNTESTED**
- 18 more test files that use saves have never run on this branch; a run of the whole suite on team/lead does not cover this branch's code (end_card_overlay, extras, far_yard, late_qa, ledger_gone, money, nan_corners, offline_gone, overlay_keys, pace, perf_bench, planting_gone, screen_input, story_scene, ui2, v10ui, vision_takeover, visions).
- The fixed game in two real windows: the laptop's screen was locked, so it was not started. It will be done by hand.
- The question with a controller, macOS, Steam Cloud, and a very large save.
- Known limits: no screen lists the copies, so an unchosen game can only be brought back by hand (docs/ARCHITECTURE.md says how). An older version of the game running beside this one still writes over its save. Two windows that write in the same few milliseconds share one temporary file name; that moment is not closed.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
