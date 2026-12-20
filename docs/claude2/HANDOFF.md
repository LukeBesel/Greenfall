# Claude 2 handoff (generated 2026-12-20T20:21Z from origin claude2/* branches)

Base 6762a03497ed4ea6f291029ba11f03225b569f63, Godot 4.7.2 headless, Linux container (4 cores, no GPU). Lanes: Fable 5.2 C201–C260, Opus 5.5 C261–C320.
Run history: launched 05:25 UTC, cut off by the account usage limit ~05:50; resumed 10:25, cut off ~11:05; resumed 15:25 (final window, hard stop before 20:00 UTC).
Each block's full report (commands, evidence type, proposed diffs) is docs/claude2/CNNN.md on its branch. Nothing here is merged or shipped. To resume a block, check out its branch and continue from the first section not marked DONE.

## C201 | claude2/C201-6762a034 @ 13553ea09 (7 commits)
- C201–C205 · Interrupted payment chains (Claude 2, Fable lane)
- C201 · Replay O029 double interruption with O011 quarantine applied
Result so far (WIP, forced state: restart on files snapshotted at each native file operation).
- C202 · Enumerate slot, temp, backup and profile write orders after spending
Result: DONE for the base (native evidence, n=1 run, deterministic file operations).
- C203 · Prove a second cancellation cannot resurrect spent balances
- C204 · Cross simultaneous drive purchase and first kit receipt
- C205 · Minimize failures against an independent transaction ledger across five planets
BLOCK STATUS: PARTIAL (C202 done on base; C201 WIP; C203, C204, C205 open)
- tests: tests/test_c2_201.gd tests/test_c2_201_dbg.gd 

## C206 | claude2/C206-6762a034 @ 7cf74be30 (8 commits)
- C206 Reachability oracle from actual motor dimensions
Result (forced state: built pens, real motor driven by FeelInput keys; run 15:37 UTC on commit
- C207 Sweep O031's rejected placements under the corrected sampler
- C208 Jumpable geometry that still blocks the tool's line of sight
- C209 Streamed against cold collision geometry at boundary cells
- C210 Smallest physically unreachable case per world plus coverage map
BLOCK STATUS: PARTIAL (C206 done; C207/C208/C209/C210 done for Verdance and Ochre, Tidewell/Rime/Anvil sweeps pending; island pockets wider than 26 m not tested)
- tests: tests/test_c2_206.gd 

## C211 | claude2/C211-6762a034 @ 9e4e0f111 (10 commits)
- C211–C215 Economy strategy search
- C211 Fit a purchase-search model to O028 measured rates
Status: PARTIAL. Rates measured and fitted; the purchase search itself is not written.
- C212 Find dominated upgrades including Compactor Pressure with full bag costs
Status: PARTIAL. Robot purchases done as a simulated dominance table; Compactor Pressure (shown in game as Bale Pressure, id `compactor_pressure`) is priced and bounded but its real-game gain is not measured.
- C213 Optimize first Mk VI with zero optional base wakes versus one wake
Status: DONE as a simulated comparison (kit crew only; see limits).
- C214 Bound finder bottlenecks over plausible travel and play rates
Status: DONE as bounds from simulated rates (no real-game finder run).
- C215 Replay cheapest feasible path and one greedy novice path through production purchases
Status: DONE as simulated replays; every path ended with the Mk VI drive bought through `Homeward.buy_drive`.
BLOCK STATUS: PARTIAL (C213, C214, C215 done as simulations; C211 rates fitted, search is an 8-plan grid; C212 robot purchases done, Bale Pressure real-game gain not measured)
- tests: tests/test_c2_211.gd 

## C216 | claude2/C216-6762a034 @ f5ca4ada3 (6 commits)
- C216–C220 Crew logistics optimization (Claude 2, Fable 5.2 lane)
- C216 Time-expanded network of real pickup and delivery candidates
Status: DONE on the fixture grid (tested); real-planet run open.
- C217 Avoidable empty journeys against a small exact solver
Status: DONE on the fixture grid (tested); real-planet run open.
- C218 Starvation when O027 painted targets outrun haulers
Status: DONE as measurement and tested prototype on the fixture grid; no production diff tested.
- C219 Fairness bound when every base competes for a final bale
Status: DONE on the fixture grid (tested). Whether real maps have ground two bases may both haul from is open (the probe's `overlap` row answers it).
- C220 Constrained assignment against live heuristics on identical ledgers
Status: DONE on the fixture grid (tested); real-planet run open.
BLOCK STATUS: PARTIAL (C216–C220 tested on the fixture grid; real-planet runs and production diffs open)
- tests: tests/test_c2_216.gd 

## C221 | claude2/C221-6762a034 @ 40f845ed3 (10 commits)
- C221–C225 Planet topology stress
- C221 Adversarial pentagon seams around site boundaries
- C222 Spherical ring distances against exhaustive shortest paths
Status: DONE (simulated result on the five real grids; no globe needed). Tests:
- C223 Duplicated ownership under rotation of the seed
Status: DONE. Tests: `test_c223_ownership_under_seed_rotation` (simulated result: real globes),
- C224 Disconnected shoreline fragments with no eligible home Skimmer
Status: DONE. Test: `test_c224_shoreline_fragments_and_home_skimmers` (simulated result: shipped
- C225 Final count invariance under changing stream order
INTERRUPTED: not started beyond reading. Plan: (a) forced state on Ochre's grid: apply one fixed
BLOCK STATUS: PARTIAL (C225 open)
- tests: tests/test_c2_221.gd 

## C226 | claude2/C226-6762a034 @ 21de3cc13 (10 commits)
- C226–C230 Restoration state replay
- C226 Capture a canonical per-cell transition log with crew and player contention
- C227 Replay the log split at every restoration stage
- C228 Compare sparse and eagerly materialized fields after skips
- C229 Audit noncommuting cleanup, plant and weather operations
- C230 Provide minimal counterexamples and deterministic replay hash breakdown
BLOCK STATUS: PARTIAL (C227 F3 garden diff untested; measurements for all five IDs done)
- tests: tests/test_c2_226.gd 

## C231 | claude2/C231-6762a034 @ d26542824 (10 commits)
- C231–C235 Save schema differential
SERIOUS: C233 save loss (world slot): a readable slot file that holds only some keys (e.g. `{"version":7}`) passes `SaveManager.well_formed`, loads as an empty game over a good `.bak`, and two saves later no file holds the progress. Test `test_c233_partial_save_must_not_replace_progress` (pending "REPRODUCED on base"; passes with the proposed diff).
SERIOUS: C233 save loss (profile): one wrong-typed value in `profile.save` (e.g. `"starseeds_total": null`, which is how JSON writes NaN) stops `CradleMode.from_dict` with a script error; the game goes on with a new profile (0 Starseeds, 1 world, no heirlooms) and after two profile saves no file holds the old one. Test `test_c233_profile_with_one_null_field` (pending "REPRODUCED on base"). 29 of 60 single wrong-typed profile fields stop the load (`test_c231_profile_fields`).
SERIOUS (bounded, old saves only): C232 currency duplication: `SaveManager.drop_ledger` (v4 -> v5) refunds Signal Jammers of the current district twice, because a save holds that district under both `world` and `districts[current_hub]`: one jammer pays 1800 cubes and 84 parts instead of 900 and 42. Test `test_c232_jammer_refund_is_paid_once`.
- C231 Infer required fields from production loads and write projections
Result so far: DONE (forced state).
- C232 Generate minimal valid historical fixtures for every migration branch
Result so far: DONE (forced state); one finding.
- C233 Detect accepted partial dictionaries that silently reset progression
Result so far: DONE (forced state); two SERIOUS findings with tested fixes, two gaps logged.
- C234 Test migration idempotence through three consecutive round trips
Result so far: DONE (forced state); no failure in production order.
- C235 Shrink incompatible combinations to a single-field regression corpus
Result so far: DONE (forced state).
BLOCK STATUS: DONE
- tests: tests/test_c2_231.gd 

## C236 | claude2/C236-6762a034 @ c7b619967 (4 commits)
- C236–C240 Timing model (Claude 2, Fable 5.2 lane)
- C236 Derive a reference timeline for paused and scaled world clocks
Result: DONE. The reference model holds against production in every case tested.
- C237 Compare identical elapsed time partitioned into jittered frames
Result: DONE. Identical game time gives the same outcome however it is cut into frames, within one frame.
- C238 Explore boundary ticks during flight, manual release and crew arrival
Result: DONE. No boundary mismatch found.
- C239 Measure compounded drift over simulated long careers
Result: DONE. Drift is bounded and tiny; it does not compound.
- C240 Validate bounded catch-up without paying or processing work twice
Result: DONE. Catch-up never pays more than the ground held and never pays a stay twice.
BLOCK STATUS: DONE
- tests: tests/test_c2_236.gd 

## C241 | claude2/C241-6762a034 @ 79f367e41 (6 commits)
- C241-C245 Streaming pressure (Claude 2, Fable 5.2 lane)
BLOCK STATUS: PARTIAL (C241 C242 C243 C244 C245 open: see each "Next step")
- tests: tests/test_c2_241.gd 

## C246 | claude2/C246-6762a034 @ 089468085 (9 commits)
- C246–C250 | Upgrade interaction graph
- C246 | Stat consumers and all effect sources
Status: DONE (tested).
Result:
- C247 | Pairs whose application order changes effective power
Status: DONE (tested).
Result:
- C248 | Cap behaviour before and after remote earnings
Status: DONE (tested). Evidence type: **simulated result** (the production pure functions `RemoteProgress.compute`, `compute_boosted`, `pending`, `add_away`, `landing_claim` and `CrewRate.fleet_work`, called on forced contexts; no landing was played, `RemoteProgress.arrive` and `OrbitCrews.catch_up` were not run).
Result:
- C249 | Legacy saves where travel drops a higher fitted tier
Status: DONE (tested); no dropping case found. Evidence type: **forced state** (levels and the hull tier written into GameState) driven through the production save, flight and load calls on real compressed save files in an isolated profile folder (`SaveManager.dev_dir`, the fixture of `tests/test_campaign_parts.gd`); no scene, `tree = null`. Not earned play.
Result:
- C250 | Worst meaningful gain per cost, outliers validated in live actions
Status: DONE (tested). Evidence type: **simulated result** for the ranking (`Economy.stat_with_upgrade_level` and `Economy.upgrade_cost` on forced contexts), **forced state** for the live purchases (`Economy.buy_upgrade`, then `Economy.evaluate_cube` for the bale price). "Gain" is the relative change of the stat the upgrade feeds, not money per minute.
Result:
BLOCK STATUS: DONE
- tests: tests/test_c2_246.gd 

## C251 | claude2/C251-6762a034 @ 239ec3b65 (11 commits)
- C251–C255 | Campaign dependency proof
- C251 Encode prerequisite edges from actual goals, flags and inventories
- C252 Identify cycles reachable only after skipping optional dialogue
- C253 Probe whether historical gate credit bypasses a required tool
- C254 Solve shortest route to the ending without optional rewards
- C255 Verify witnesses on production predicates and report unsatisfied assumptions
BLOCK STATUS: PARTIAL (C251–C253 done; C254 exact minimum open, bounds 47..51; C255 Verdance leg not replayed)
- tests: tests/test_c2_251.gd 

## C256 | claude2/C256-6762a034 @ cf1450670 (9 commits)
- C256–C260 | Combined crash replay
- C256 | Cross-branch manifest of accepted fixes and exact dependency order
Status: DONE (snapshot of origin at 2026-12-20 10:28Z; not refreshed in the final window).
- C257 | Pairwise interactions of the three most serious wallet diffs
Status: DONE.
- C258 | Mixed migration and game-version rollbacks on copied fixtures
Status: DONE (fixtures are generated by production code and then rewritten, not copied from a player's machine:
Result so far:
- C259 | Two consecutive faults, three resume entry points
Status: DONE.
- C260 | Minimized re-runnable acceptance suite and residual risk ranking
Status: DONE.
BLOCK STATUS: DONE
- tests: tests/test_c2_256.gd 

## C261 | claude2/C261-6762a034 @ 90eb65e80 (12 commits)
- C261 Measure time and local clears between 14 and 15 percent from an earned checkpoint
Result (earned play from a forced checkpoint, accelerated x4, perfect presses): **walker FAIL** —
Result (earned crew play from a forced checkpoint, x4, Lumi idle at Bell Moorings): **15% at +378.6
- C261 result
- C262 Compare manual cleanup against waking another reachable base
- C263 Record time from full bag to sale when hundreds of bales wait
- C264 Trace new actions available at 15, 20, 25 and 30 percent with 35 fixture
- C264 in-game trace (forced state, 2026-12-20 15:4xZ)
- C265 Verify Rime transition and immediate safe return without a second grant
BLOCK STATUS: DONE
- tests: tests/test_c2_261.gd 

## C266 | claude2/C266-6762a034 @ 862010a7c (9 commits)
SERIOUS (candidate, scope narrowed 16:00Z): C270 · a close during a new planet's arrival hop leaves the new slot unsaved while the profile already points at it. Confirmed loss of kit/carried Parts/crew on a direct `--orbit` boot (dev/QA path, and any path that loads the current world without the title). The real title Continue probably recovers: `CradleMode.read_continue_save` falls back to the newest saved world (Rime) and a relaunch goes through `select_world`, which prepares the unsaved world with its kit. Title-path run pending. Test: `tools/claude2/c266/c270.sh arrival`; tested fix in the C270 section.
- C266 · Walk from first landing to a usable station with starter gear
- C267 · No-purchase path to the first meaningful automation option
- C268 · Return to Tidewell with one new upgrade and measure the same task
- C269 · Worst cold-world route when optional yards stay asleep
Result so far:
- C270 · Departure at the 45 % fixture with a launch interrupted by reload
BLOCK STATUS: PARTIAL (C270 open: fix under test)
- tests: tests/test_c2_266.gd 

## C271 | claude2/C271-6762a034 @ 684a1c83b (11 commits)
- C271–C275 · Anvil finish (Claude 2, Opus 5.5 lane)
- C271 · first affordable local purchase under a minimum arrival wallet — PASS (forced state on production calls)
- C272 · real finds required for first, middle and last base wake — RESULT (simulated ladder on production wake calls + native real-finder pay)
Result (Anvil, minimum wallet 1500 Parts, base finder cap):
- C273 · O030 finder change vs manual harvest, identical seeds — RESULT (native real-finder runs base vs patched; simulated ladder)
- C274 · late objectives actionable after optional earlier rewards — WIP
Result so far (forced state, production PlanetSteps / Objectives.value_of / HubPlan.wake):
- C275 · final launch eligibility through partial and full restoration histories — NOT STARTED
BLOCK STATUS: PARTIAL (C274, C275 open)
- tests: tests/test_c2_271.gd 

## C276 | claude2/C276-6762a034 @ 2f36850a2 (9 commits)
- C278 — Unprompted downtime before West Bank after early spending · RESULT (simulated result)
- C276 — Input-only novice route with deliberate wrong station visits · RESULT (earned play + one forced-state unit test)
Result (wv3, 313 s wall, 17.5 game min to the end of `robot`): 10 goal steps, **33 wrong station visits** (Locker, trash bin, Workbench off-card, gnome egg, pet Biscuit, Signal Tower, Bot Bay). All 33 kept the card, 32 kept the beam (the exception is the bin purchase above), and 33 of 33 gave control back via Tab/Esc. Detours cost 12–38 game s per step. The Locker opens a pausing overlay (`LockerPanel.open_overlay`, CanvasLayer 40) that neither the world fields nor `any_modal_open()` name. Esc closes it. Side effects: gnome egg +1 collectible, Biscuit treat sets a flag, Signal Tower E says "needs 900 cubes · 60 parts" (no spend). Compact evidence: `tools/claude2/c276/evidence/c276_wv3.json` (visits, steps, fails, final snapshot). Control (ctl4, before the step-fail fix) completed checklist→power in the same times within noise (checklist 13.5 s, compartment 49.9 s, baler 123.9 s, power 48.4 s).
- C277 — Recovery when the player misses the first release notice · NOT STARTED
- C279 — Check every first-hour instruction against the action actually accepted · NOT STARTED (watch hook in novice.gd only)
- C280 — Replay a missed radio and map tutorial after a saved interruption · NOT STARTED
Status: PENDING. The first attempt timed out (600 s) waiting for a shared Godot slot; a rerun is in progress.
BLOCK STATUS: PARTIAL (C276 test run pending; C277, C279, C280 open; C278 measured with simulated evidence)
- tests: tests/test_c2_276.gd 

## C281 | claude2/C281-6762a034 @ 214c2789c (9 commits)
- C281 Earned backlog with fewer haulers than cleaners
- C282 Ownership of stacked bales after Lumi moves one
- C283 Clearance time after a second collector
- C284 Compacted loads identical across hub sleep
- C285 Earliest safe intervention
BLOCK STATUS: PARTIAL (C281, C284 open)
- tests: tests/test_c2_282.gd tests/test_c2_283.gd tests/test_c2_284.gd tests/test_c2_285.gd 

## C286 | claude2/C286-6762a034 @ 714ba9585 (11 commits)
- C286 · Actual electronics and metal yields from matched pickup routes
- C287 · Crew cleaning vs future finder opportunities
- C288 · Finder pickup after Lumi touches the same piece first
- C289 · Cost recovery of scanner investments (no-dig)
- C290 · Mandatory purchases whose eligible source can be exhausted
BLOCK STATUS: DONE
- tests: tests/test_c2_286.gd tests/test_c2_287.gd tests/test_c2_288.gd tests/test_c2_289.gd 

## C291 | claude2/C291-6762a034 @ 56b4898b6 (7 commits)
- C291–C295 Optional companion rewards (Claude 2)
- C291 Trace untamed, fed and selected states across world reloads
Result so far: PASS. `test_c291_basic_lifecycle_across_reload_and_travel` (untamed -> fed -> selected -> save/Continue -> travel -> back) and `test_c291_random_walk_against_ledger`: seeded random walk, 6400 steps in 2612 ms, ledger compared after every step, 0 divergences. Op counts in the passing run: save 2414, reload 2220, befriend 1418, choose 1283, travel 699, travel_with_pet 601, dress 552, title_switch 509, crash 389, bank_crash 134, pet_wild 127 (adopted 32), looks-only 131. Covers all 11 pets, per-pet hats, adopted wild cat per world, Juno found, looks-only and the three companion multipliers.
- C292 Verify duplicate treats cannot consume inventory twice
Result so far: PASS. The treat pouch is free (no inventory item is consumed), so the risk is duplicate rewards, not double spending. In `test_c292_repeated_treats_change_only_one_friend_entry`, 55 presses through the real Interactables registry plus 22 direct re-entrant `_feed` calls across 11 pets led to 11 accepted presses. Only `flags.pet_friends` changed in the save projection: no currency, stat, upgrade or other flag moved. `test_c292_treat_across_crash_and_save_boundary`: a feed lost to a crash rolls back and is offered again; after a save it is never offered again and `befriend` refuses. `test_c292_duplicate_friend_names_from_damaged_save_fold_on_travel`: a damaged save holding Bandit twice is folded to one entry by the Locker merge on travel. `test_c292_crumbs_double_press_and_trinket_once`: a double press inside the 4 s cooldown is ignored and the crumb_bag trinket is granted once. `test_c292_wild_cat_petting_spam_adopts_once`: 21 pets adopt one cat, and a second cat never replaces her.
- C293 Probe whether an inactive companion keeps any gameplay bonus
Result so far: PASS. `test_c293_only_the_chosen_pet_with_bonuses_on_changes_stats` ran 66 state checks via `Economy.stat` (stranger / befriended / previewed in the Locker / chosen / chosen+looks-only / unchosen again). Only the state "chosen with bonuses on" differs from base, by exactly x1.03 on its own stat, and the base value comes back exactly (no drift). In `test_c293_aids_hats_and_wild_cat_are_cosmetic_when_inactive`, aids (night lens, spring paw), the adopted wild cat, hats and Juno add nothing while inactive, and pets never touch the crew's `robot_stat`. In `test_c293_unfound_juno_runs_no_perks_even_with_max_tiers`, an unfound Juno with max carried tiers runs 50 director frames with no Auto-Scan or Tidy Tug clock and no bot spawned. In `test_c293_perk_agrees_with_follower_for_odd_saved_values`, corrupt `trail_cat` values (99, -5, 11, 3.0, 3.9, "abc", true, null) always give a perk that agrees with the visible follower (`chosen()`).
- C294 Exercise duplicate cosmetic IDs across pets and robot inventories
Result so far: PASS. `tools/claude2/c291/scan_ids.py` lists IDs that appear in several cosmetic namespaces. In `test_c294_pet_hat_refuses_ids_owned_in_other_namespaces`, 17 foreign IDs owned in their other namespaces are all refused as pet hats, and `cat_hat_N` is never written: the slot-prefixed ownership keys keep each namespace from granting another. In `test_c294_one_hat_on_many_wearers_stays_one_receipt`, one Glim hat worn by Juno and every befriended pet goes through save, Continue, two planets and a title switch. It stays one receipt, every wearer keeps its own choice, and removing it from one wearer leaves the others. In `test_c294_shape_family_hat_alias_adds_no_receipt`, the cap family alias allowed 8 and refused 14 across 9 families, and wearing an alias adds no receipt.
- C295 Prove missing optional content never blocks a required objective
Result so far: PASS. In `test_c295_any_pending_post_trip_goal_keeps_the_route_to_launch`, each of 53 post-trip optional goals is put first in line, unfinished, one at a time (pet_cat, spot_deer, shards, radio, builder, eggs, late garden, ...). The required restoration card still comes up and climbs the full ladder to "Launch home" every time. The fixture mirrors tests/test_story_arc.gd. In `test_c295_required_gates_ignore_optional_and_broken_companion_state`, the required gates read the same with no optional content, with every companion reward, and with broken state (unknown pet, missing hat, bad wild cat record, bad Juno/looks-only values). In `test_c295_broken_optional_state_survives_real_save_load_and_travel`, that broken state loads through the real SaveManager and the Locker merge with 0 script errors, and companion actions still work afterwards.
BLOCK STATUS: DONE
- tests: tests/test_c2_291.gd tests/test_c2_292.gd tests/test_c2_295.gd 

## C296 | claude2/C296-6762a034 @ 83ac93030 (11 commits)
- C296–C300 · Archive continuity (Claude 2)
- C296 · Map every clue to a reachable physical collectible and archive key
- C297 · Pickup persistence through reboot before a toast closes
- C298 · One-use disc consumption across interrupted transitions (silent mocks)
- C299 · Unlocked random playlist after migrating empty libraries
- C300 · Final archive gaps after an ending replay without online access
BLOCK STATUS: PARTIAL (final combined rerun pending; all five IDs have tests and results)
- tests: tests/test_c2_296.gd tests/test_c2_297.gd tests/test_c2_298.gd tests/test_c2_299.gd tests/test_c2_300.gd 

## C301 | claude2/C301-6762a034 @ 388c58b29 (13 commits)
SERIOUS: C304 — mashing A on the Requests board: after the last Claim, `ContractsPanel._rebuild` falls back to `find_prev_valid_focus()` = the bench's `Close [Y]` button; the next A closes the bench, the next A (interact) reopens it on Upgrades and the next A buys a row the player never saw (baler 0->1, 80 cubes, ~190 ms into the mash). Unintended currency spend (forced board state; pad only). Test: `--c2-case=c304`, check `C304 P3: the A mash after the last reward bought nothing`.
- C301 — Trace a complete station interaction without pointer injection
- C302 — Lose focus while choosing a build and resume on a different device
- C303 — Recover a remapped action after a modal closes on a flight tick
- C304 — Exercise repeated confirm input over a reward and a purchase in succession
- C305 — Report shortest input sequence to any unrecoverable focus state
BLOCK STATUS: PARTIAL (C305 open)

## C306 | claude2/C306-6762a034 @ 4e9fb76e0 (10 commits)
SERIOUS: C308 save loss when the save file is locked (Windows AV/backup/cloud scanner; native stand-in chattr +i): write_dict leaves the newer save in <save>.tmp, load_game/_read_copy prefer the stale <save>, the next save overwrites the .tmp; background autosave fails silently. Test: tests/test_c2_308.gd test_locked_save_foreground_save_fails_and_newer_tmp_is_passed_over, test_locked_save_during_background_autosave_and_profile_switch.
- C306 · Round-trip copied test profiles under spaces and non-ASCII directories
- C307 · Profile-name collisions under case and Unicode normalization
- C308 · Denied temporary rename during profile switching
Result at base 6762a034 (native denial, forced state; `/tmp/c30x.log` lines):
BLOCK STATUS: PARTIAL (C308 fix test open; C309, C310 not started)
- tests: tests/test_c2_306.gd tests/test_c2_306_xdg.gd tests/test_c2_307.gd tests/test_c2_308.gd 

## C311 | claude2/C311-6762a034 @ f78b7417f (10 commits)
- C311–C315 Long-session resource use
- C311 Record retained nodes after repeated hub transitions
Result: retained nodes after repeated hub transitions are all under `SphereJunkView` (+534 c1->c6, Node3D/MeshInstance3D/StaticBody3D/CollisionShape3D heaps and wrecks kept for cells passed over), the O053 item 4 mechanism, and they saturate as the route stops showing new cells (+341, +127, +1, +40, +28). Outside the junk view the tree is flat to within 5 nodes over 18 hops on a two-hub route; no static container rose (container_delta empty), no listener was added, nothing orphaned. The only non-junk change was `hub_purpose.gd` 8 -> 11 nodes at c6 (2 MeshInstance3D + 1 Node3D), one sample, classifier "noisy" (not a monotone climb). Two distinct far hubs per cycle (O053 used one), so this extends O053's single-route result; no new leak.
- C312 Separate cache growth from leaked object references over identical loops
Result (n=6, `run.sh planets6 --c2-mode=planets --c2-n=6 --c2-audit`, wall 791 s, evidence `evidence/planets6.txt`): of 41 audited static/autoload containers exactly one is not a cache: `Settings._text_binds` verdict `leak?` (entries 20,40,...,120 at home; 30,...,130 away: +20 per round trip, linear, dead=0 because the freed Label sits behind a WeakRef inside a lambda, see below). All others: cache (flat). Home samples: nodes 5644 x6, resources 2453 x6, orphans 0, listeners 341 -> 541 (+40/trip = 2 per bind), objects 18134 -> 18660 (+106/trip, linear), static 1410.1 -> 1429.3 MB (+3.9 MB/trip, linear). So: cache growth = none beyond first-visit fills; leaked references = Settings bind_text (known, O053 item 2); plus an unattributed +106 objects / +3.9 MB per trip that no audited container, node or resource explains (n=4 table below agrees).
- C313 Measure retained audio players after cancelling story playback
- C314 Count duplicate listeners after repeated world and title returns
- C315 Deliver a small repeatable growth benchmark with false-positive bounds
BLOCK STATUS: PARTIAL (C312 attribution of +106 objects/trip open, C314 n>=5 + GUT test result open)
- tests: tests/test_c2_312.gd tests/test_c2_313.gd tests/test_c2_314.gd tests/test_c2_315.gd 

## C316 | claude2/C316-6762a034 @ ab6596bf3 (9 commits)
- C316 Cross-index duplicate serious Opus and Fable claims by cause and SHA
- C317 Replay highest-risk unverified fix on its stated base
- C318 Critical tests still fail when their fix is removed
- C319 / C320
BLOCK STATUS: PARTIAL (C318-C320 open)
- tests: tests/test_c2_316.gd tests/test_c2_318.gd 

