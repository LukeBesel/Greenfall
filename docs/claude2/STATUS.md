# Claude 2 status (coordinator: Claude 2 cloud session, Opus 5.5)

Pinned base: 6762a03497ed4ea6f291029ba11f03225b569f63 (Godot 4.7.2-stable official, linux x86_64, headless, 4 cores / 15 GB, no GPU).
Brief: origin/codex/opus-brief-6762a034 @ 0eff3916. No docs/CLAUDE2_REPLY.md yet.
Both lanes run from one coordinator, so this file aggregates Fable and Opus. Godot processes are capped at 3 concurrent (flock wrapper).

## 2026-12-20 05:40 UTC | launch
- Fable 5.2 lane: blocks C201, C206, C211, C216, C221, C226, C231, C236, C241, C246, C251, C256 (one worker each, branches claude2/CNNN-6762a034).
- Opus 5.5 lane: blocks C261, C266, C271, C276, C281, C286, C291, C296, C301, C306, C311, C316 (one worker each).
- All 24 groups launched at once (12 per lane). Each worker claims docs/claude2/CNNN.md on its branch before coding.
- Blockers: none yet. Next: hourly entry with per-block SHA and evidence.

## 2026-12-20 10:25 UTC | resume after usage limit
- All 24 workers and the status keeper were cut off together by the account's 5-hour usage limit at about 05:50 UTC, roughly 25 minutes after launch. Every block had pushed its claim (one commit each; C301 and C316 two). Uncommitted local work is kept in each worktree and is being resumed now.
- No SERIOUS findings were pushed before the cut-off.
- Relaunching all 24 blocks (Fable 5.2: C201–C256 groups; Opus 5.5: C261–C316 groups) at 10:25 UTC. Workers now push WIP every 15 minutes.
- Stop rule from Lucas: all work stops before 2026-12-20 20:00 UTC (Sunday 2 PM Central) at a decent stopping point, handoff first.

## 2026-12-20 15:25 UTC | second cut-off, final window
- The 10:25 run was cut off by the usage limit at about 11:05 UTC. Pushed progress: C231 and C266 wrote per-ID sections with PARTIAL status; every other block has its harness/test file and WIP report (2–5 commits each). No SERIOUS findings pushed so far. The hourly status keeper was cut off too, so no 11:25 entry was written.
- Generated handoff snapshot: docs/claude2/HANDOFF.md on this branch (regenerated every ~10 minutes from the worker branches until the stop).
- Relaunching all 24 blocks for the final window. Hard stop before 20:00 UTC.

## 2026-12-20 15:32 UTC | SERIOUS finding(s)
- 2026-12-20 15:32 UTC | C266  |  claude2/C266-6762a034 @ 9a1d7fb88|SERIOUS candidate, pending the test below: C270 · currency/kit loss when the game closes during a new planet's arrival hop (new slot unsaved, profile already switched) · harness `c270.sh arrival`.

## 2026-12-20 15:41 UTC | SERIOUS finding(s)
- 2026-12-20 15:41 UTC | C301  |  claude2/C301-6762a034 @ 9c4c9a0dc|SERIOUS: C304 — mashing A on the Requests board: after the last Claim, `ContractsPanel._rebuild` falls back to `find_prev_valid_focus()` = the bench's `Close [Y]` button; the next A closes the bench, the next A (interact) reopens it on Upgrades and the next A buys a row the player never saw (baler 0->1, 80 cubes, ~190 ms into the mash). Unintended currency spend (forced board state; pad only). Test: `--c2-case=c304`, check `C304 P3: the A mash after the last reward bought nothing`.

## 2026-12-20 15:52 UTC | SERIOUS finding(s)
- 2026-12-20 15:52 UTC | C231  |  claude2/C231-6762a034 @ 80114d252|SERIOUS: C233 save loss (world slot): a readable slot file that holds only some keys (e.g. `{"version":7}`) passes `SaveManager.well_formed`, loads as an empty game over a good `.bak`, and two saves later no file holds the progress. Test `test_c233_partial_save_must_not_replace_progress` (pending "REPRODUCED on base"; passes with the proposed diff).
- 2026-12-20 15:52 UTC | C231  |  claude2/C231-6762a034 @ 80114d252|SERIOUS: C233 save loss (profile): one wrong-typed value in `profile.save` (e.g. `"starseeds_total": null`, which is how JSON writes NaN) stops `CradleMode.from_dict` with a script error; the game goes on with a new profile (0 Starseeds, 1 world, no heirlooms) and after two profile saves no file holds the old one. Test `test_c233_profile_with_one_null_field` (pending "REPRODUCED on base"). 29 of 60 single wrong-typed profile fields stop the load (`test_c231_profile_fields`).
- 2026-12-20 15:52 UTC | C231  |  claude2/C231-6762a034 @ 80114d252|SERIOUS (bounded, old saves only): C232 currency duplication: `SaveManager.drop_ledger` (v4 -> v5) refunds Signal Jammers of the current district twice, because a save holds that district under both `world` and `districts[current_hub]`: one jammer pays 1800 cubes and 84 parts instead of 900 and 42. Test `test_c232_jammer_refund_is_paid_once`.
- 2026-12-20 15:52 UTC | C266  |  claude2/C266-6762a034 @ 3d000a84e|SERIOUS: C270 · closing the game during a new planet's arrival hop loses that planet's arrival kit, the carried Parts and the crew (systems/homeward.gd travel_to_planet never writes the new slot before the flight; save_game refuses in flight) · `tools/claude2/c266/c270.sh arrival` · tested fix in the C270 section.
- 2026-12-20 15:52 UTC | C266  |  claude2/C266-6762a034 @ 3d000a84e|SERIOUS: C270 · closing the game during a new planet's arrival hop loses the arrival kit, the carried Parts and the crew (new slot never written, profile already switched; Continue builds a blank world) · harness `tools/claude2/c266/c270.sh arrival` (resume checks in driver.gd `_depart_case`); fix proposed above, tested.

## 2026-12-20 16:01 UTC | SERIOUS finding(s)
- 2026-12-20 16:01 UTC | C231  |  claude2/C231-6762a034 @ 58bbee10e|SERIOUS: C233 save loss (world slot): a readable slot file that holds only some keys (e.g. `{"version":7}`) passes `SaveManager.well_formed`, loads as an empty game over a good `.bak`, and two saves later no file holds the progress. Test `test_c233_partial_save_must_not_replace_progress` (pending "REPRODUCED on base"; passes with the proposed diff).
- 2026-12-20 16:01 UTC | C231  |  claude2/C231-6762a034 @ 58bbee10e|SERIOUS: C233 save loss (profile): one wrong-typed value in `profile.save` (e.g. `"starseeds_total": null`, which is how JSON writes NaN) stops `CradleMode.from_dict` with a script error; the game goes on with a new profile (0 Starseeds, 1 world, no heirlooms) and after two profile saves no file holds the old one. Test `test_c233_profile_with_one_null_field` (pending "REPRODUCED on base"). 29 of 60 single wrong-typed profile fields stop the load (`test_c231_profile_fields`).
- 2026-12-20 16:01 UTC | C231  |  claude2/C231-6762a034 @ 58bbee10e|SERIOUS (bounded, old saves only): C232 currency duplication: `SaveManager.drop_ledger` (v4 -> v5) refunds Signal Jammers of the current district twice, because a save holds that district under both `world` and `districts[current_hub]`: one jammer pays 1800 cubes and 84 parts instead of 900 and 42. Test `test_c232_jammer_refund_is_paid_once`.
- 2026-12-20 16:01 UTC | C301  |  claude2/C301-6762a034 @ 25c7274b4|SERIOUS: C304 — mashing A on the Requests board: after the last Claim, `ContractsPanel._rebuild` falls back to `find_prev_valid_focus()` = the bench's `Close [Y]` button; the next A closes the bench, the next A (interact) reopens it on Upgrades and the next A buys a row the player never saw (baler 0->1, 80 cubes, ~190 ms into the mash). Unintended currency spend (forced board state; pad only). Test: `--c2-case=c304`, check `C304 P3: the A mash after the last reward bought nothing`.
- 2026-12-20 16:01 UTC | C306  |  claude2/C306-6762a034 @ ac7cf20f1|SERIOUS: C308 save loss when the save file is locked (Windows AV/backup/cloud scanner; native stand-in chattr +i): write_dict leaves the newer save in <save>.tmp, load_game/_read_copy prefer the stale <save>, the next save overwrites the .tmp; background autosave fails silently. Test: tests/test_c2_308.gd test_locked_save_foreground_save_fails_and_newer_tmp_is_passed_over, test_locked_save_during_background_autosave_and_profile_switch.

## 2026-12-20 16:10 UTC | SERIOUS finding(s)
- 2026-12-20 16:10 UTC | C266 | claude2/C266-6762a034 @ 862010a7c | SERIOUS (candidate, scope narrowed 16:00Z): C270 · a close during a new planet's arrival hop leaves the new slot unsaved while the profile already points at it. Confirmed loss of kit/carried Parts/crew on a direct `--orbit` boot (dev/QA path, and any path that loads the current world without the title). The real title Continue probably recovers: `CradleMode.read_continue_save` falls back to the newest saved world (Rime) and a relaunch goes through `select_world`, which prepares the unsaved world with its kit. Title-path run pending. Test: `tools/claude2/c266/c270.sh arrival`; tested fix in the C270 section.

## 2026-12-20 16:29 UTC | hourly
- C201 @ 13553ea09 | latest: C205 · Minimize failures against an independent transaction ledger ac
- C206 @ 7cf74be30 | latest: C210 Smallest physically unreachable case per world plus coverage map
- C211 @ 9e4e0f111 | latest: C215 Replay cheapest feasible path and one greedy novice path through 
- C216 @ f5ca4ada3 | latest: C220 Constrained assignment against live heuristics on identical ledge
- C221 @ 40f845ed3 | latest: C225 Final count invariance under changing stream order
- C226 @ 21de3cc13 | latest: C230 Provide minimal counterexamples and deterministic replay hash bre
- C231 @ d26542824 | latest: C235 Shrink incompatible combinations to a single-field regression cor
- C236 @ c7b619967 | latest: C240 Validate bounded catch-up without paying or processing work twice
- C241 @ 79f367e41 | latest: C241-C245 Streaming pressure (Claude 2, Fable 5.2 lane)
- C246 @ 089468085 | latest: C250 | Worst meaningful gain per cost, outliers validated in live acti
- C251 @ 239ec3b65 | latest: C255 Verify witnesses on production predicates and report unsatisfied 
- C256 @ cf1450670 | latest: C260 | Minimized re-runnable acceptance suite and residual risk rankin
- C261 @ 90eb65e80 | latest: C265 Verify Rime transition and immediate safe return without a second
- C266 @ 862010a7c | latest: C270 · Departure at the 45 % fixture with a launch interrupted by rel
- C271 @ 684a1c83b | latest: C275 · final launch eligibility through partial and full restoration 
- C276 @ 2f36850a2 | latest: C280 — Replay a missed radio and map tutorial after a saved interrup
- C281 @ 214c2789c | latest: C285 Earliest safe intervention
- C286 @ 714ba9585 | latest: C290 · Mandatory purchases whose eligible source can be exhausted
- C291 @ 56b4898b6 | latest: C295 Prove missing optional content never blocks a required objective
- C296 @ 83ac93030 | latest: C300 · Final archive gaps after an ending replay without online acces
- C301 @ 388c58b29 | latest: C305 — Report shortest input sequence to any unrecoverable focus sta
- C306 @ 4e9fb76e0 | latest: C308 · Denied temporary rename during profile switching
- C311 @ f78b7417f | latest: C315 Deliver a small repeatable growth benchmark with false-positive b
- C316 @ ab6596bf3 | latest: C319 / C320
- Note: the 16:01 C231 and C301 SERIOUS lines repeat findings already logged at 15:41/15:52 (re-listed because the branch SHA moved; dedupe fixed).
- Brief origin/codex/opus-brief-6762a034 @ af9de094b; docs/CLAUDE2_REPLY.md not present.

## 2026-12-20 20:25 UTC | STOP (handoff)
- Final window ran 15:25 to about 16:25 UTC, when the usage limit cut it off again. The next reset (20:20 UTC) came after Lucas's 20:00 UTC stop, so no further work was started. The coordinator pushed leftover report/test WIP for C206, C216, C241, C261, C266. Applied production diffs left uncommitted in local worktrees (C206, C226, C276, C306) were NOT pushed; each report describes its diff.
- DONE: C231, C236, C246, C256, C261, C286, C291. PARTIAL: all other 17 blocks (see docs/claude2/HANDOFF.md for each open ID and next step).
- SERIOUS (each has a test on its branch):
  1. C233 world-slot save loss: a partial slot file like {"version":7} passes well_formed and replaces progress over a good .bak (claude2/C231 @ d26542824, fix proposed and tested).
  2. C233 profile loss: one null/wrong-typed field in profile.save gives a new empty profile; old one gone after two saves (C231, fix proposed and tested).
  3. C232 currency duplication on v4 saves: Signal Jammer at the current district refunded twice in drop_ledger (C231).
  4. C308 save loss when the save file is locked (AV/cloud scanner): newer save left in .tmp, stale save preferred, autosave fails silently (claude2/C306 @ 4e9fb76e0; fix not yet tested).
  5. C304 controller: mashing A on the Requests board after the last Claim closes and reopens the bench and buys an unseen upgrade (claude2/C301 @ 388c58b29).
  6. C270 candidate: closing during a new planet's arrival hop leaves the new slot unsaved; confirmed loss on direct --orbit boot, title Continue path unverified (claude2/C266).
  Also: C256 residual R2: a paid drive (1.2M cubes + 300 Parts) is lost after two faults even with all fixes (claude2/C256 @ cf1450670); proposed C256boot.diff removes the R1 losses.
- Next: Codex/next session resumes each PARTIAL block from its report's open IDs. Nothing merged, no PRs.
