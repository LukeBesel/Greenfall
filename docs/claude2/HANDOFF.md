# Claude 2 handoff (generated 2026-12-20T15:32Z from origin claude2/* branches)

Base 6762a03497ed4ea6f291029ba11f03225b569f63, Godot 4.7.2 headless, Linux container (4 cores, no GPU). Lanes: Fable 5.2 C201–C260, Opus 5.5 C261–C320.
Run history: launched 05:25 UTC, cut off by the account usage limit ~05:50; resumed 10:25, cut off ~11:05; resumed 15:25 (final window, hard stop before 20:00 UTC).
Each block's full report (commands, evidence type, proposed diffs) is docs/claude2/CNNN.md on its branch. Nothing here is merged or shipped. To resume a block, check out its branch and continue from the first section not marked DONE.

## C201 | claude2/C201-6762a034 @ bff7942ea (4 commits)
- C201–C205 · Interrupted payment chains (Claude 2, Fable lane)
- C201 · Replay O029 double interruption with O011 quarantine applied
Result so far: WIP. Test written (every crash point of the first flight to Ochre ×
- C202 · Enumerate slot, temp, backup and profile write orders after spending
Result so far: WIP. Test written; asserts the order of a save after a spend is
- C203 · Prove a second cancellation cannot resurrect spent balances
- C204 · Cross simultaneous drive purchase and first kit receipt
- C205 · Minimize failures against an independent transaction ledger across five planets
BLOCK STATUS: PARTIAL (C201 and C202 WIP; C203, C204, C205 open)
- tests: tests/test_c2_201.gd tests/test_c2_201_dbg.gd 

## C206 | claude2/C206-6762a034 @ d2898cd31 (3 commits)
- C206 claim
- tests: tests/test_c2_206.gd 

## C211 | claude2/C211-6762a034 @ 28b326728 (4 commits)
- C211–C215 Economy strategy search
- C211 Fit a purchase-search model to O028 measured rates
Status: PARTIAL. Rates measured and fitted; the purchase search itself is not written.
- C212 Find dominated upgrades including Compactor Pressure with full bag costs
Status: NOT DONE (two partial observations).
- C213 Optimize first Mk VI with zero optional base wakes versus one wake
Status: NOT STARTED. Useful inputs already measured: one wake multiplies trade by 3.5 (kit crew 55 → 105 money/min because the 20.25 hex bonus is trade-free) and doubles Parts per find.
- C214 Bound finder bottlenecks over plausible travel and play rates
Status: PARTIAL (rates measured; bounds not computed).
- C215 Replay cheapest feasible path and one greedy novice path through production purchases
Status: NOT STARTED. The fixture's `buy()` and `assert_ledger()` are ready for it.
BLOCK STATUS: PARTIAL (C211 and C214 measured but not finished; C212, C213, C215 open)
- tests: tests/test_c2_211.gd 

## C216 | claude2/C216-6762a034 @ c7c190247 (4 commits)
- C216–C220 Crew logistics optimization (Claude 2, Fable 5.2 lane)
- C216 Time-expanded network of real pickup and delivery candidates
Status: DONE on the fixture grid (tested); real-planet run open.
- C217 Avoidable empty journeys against a small exact solver
Status: WIP — see below (updated as results land).
- C218 Starvation when O027 painted targets outrun haulers
Status: WIP — probe exists (`test_c218_probe`, five dispatch policies: live, age, oldest, assign, minimax), no asserted result yet.
- C219 Fairness bound when every base competes for a final bale
Status: WIP — probe exists (`test_c219_probe`), no asserted result yet.
- C220 Constrained assignment against live heuristics on identical ledgers
Status: WIP — probe exists (`test_c220_probe`), no asserted result yet.
BLOCK STATUS: PARTIAL (C217, C218, C219, C220 open)
- tests: tests/test_c2_216.gd 

## C221 | claude2/C221-6762a034 @ 4699ff6e9 (5 commits)
- C221–C225 Planet topology stress
- C221 Adversarial pentagon seams around site boundaries
- C222 Spherical ring distances against exhaustive shortest paths (WIP)
Result so far: tests written, not yet run to completion at this commit (`test_c222_rings_against_exhaustive_bfs`,
- C223 Duplicated ownership under rotation of the seed (WIP)
Result so far: tests written, not yet run (`test_c223_ownership_under_seed_rotation`: real globes under 7-8 seeds per
- C224, C225
BLOCK STATUS: PARTIAL (C222 WIP, C223 WIP, C224 and C225 open)
- tests: tests/test_c2_221.gd 

## C226 | claude2/C226-6762a034 @ 6392b436d (4 commits)
- C226–C230 Restoration state replay
- C226 Capture a canonical per-cell transition log with crew and player contention

## C231 | claude2/C231-6762a034 @ 07d8d6051 (4 commits)
- C231–C235 Save schema differential
- C231 Infer required fields from production loads and write projections
- C232 Generate minimal valid historical fixtures for every migration branch
- C233 Detect accepted partial dictionaries that silently reset progression
- C234 Test migration idempotence through three consecutive round trips
- C235 Shrink incompatible combinations to a single-field regression corpus
BLOCK STATUS: PARTIAL (C231-C235 open, WIP)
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

## C241 | claude2/C241-6762a034 @ 45903d176 (5 commits)
- C241-C245 Streaming pressure (Claude 2, Fable 5.2 lane)
- tests: tests/test_c2_241.gd 

## C246 | claude2/C246-6762a034 @ 0c9c4b3d8 (5 commits)
- C246–C250 | Upgrade interaction graph
- C246 | Stat consumers and all effect sources
Status: DONE (tested).
Result:
- C247 | Pairs whose application order changes effective power
Status: DONE (tested).
Result:
- C248 | Cap behaviour before and after remote earnings
Status: NOT STARTED. Next step: locate the remote / away earnings path (grep `offline`, `away`, `remote` in `systems/`), force a context at each capped stat (heirloom max, decor charm cap 0.08, nursery cap 0.06, upgrade max_level), record `Economy.stat` and upgrade caps before and after applying remote earnings with a fake clock, and assert no cap is exceeded or reset. `G.apply_ctx` / `G.restore` already save and restore currencies, income log and crew sales for this.
- C249 | Legacy saves where travel drops a higher fitted tier
Status: NOT STARTED. Next step: find where travel rewrites fitted robot tiers (grep `tier` in the travel / planet switch and save migration code), build legacy save dictionaries in memory (no real saves, unique `--save-dir` if a file is needed), travel, and compare the fitted tier before and after.
- C250 | Worst meaningful gain per cost, outliers in live actions
Status: NOT STARTED. Next step: for every upgrade level use `Economy.upgrade_cost(id, lv)` and `G.ref_value` before and after to rank relative stat gain per cube; validate the bottom outliers with a live `Economy.buy_upgrade` and the reading production line listed in the C246 READERS table. Check claude2/C211 (dominated upgrades, C212) first to avoid duplicating it.
BLOCK STATUS: PARTIAL (C248, C249, C250 open)
- tests: tests/test_c2_246.gd 

## C251 | claude2/C251-6762a034 @ 20533fc4f (4 commits)
- C251–C255 | Campaign dependency proof
- C251 claim
- tests: tests/test_c2_251.gd 

## C256 | claude2/C256-6762a034 @ 0028f1433 (5 commits)
- C256–C260 | Combined crash replay
- C256 | Cross-branch manifest of accepted fixes and exact dependency order
Status: IN PROGRESS (claimed 2026-12-20T05:27:05Z)
- tests: tests/test_c2_256.gd 

## C261 | claude2/C261-6762a034 @ 951078713 (6 commits)
- C261 Measure time and local clears between 14 and 15 percent from an earned checkpoint
Result (earned play from a forced checkpoint, accelerated x4, perfect presses): **walker FAIL** —
- C262 Compare manual cleanup against waking another reachable base
- C263 Record time from full bag to sale when hundreds of bales wait
- C264 Trace new actions available at 15, 20, 25 and 30 percent with 35 fixture
- C265 Verify Rime transition and immediate safe return without a second grant
BLOCK STATUS: PARTIAL (C261 WIP, C262, C263 open; C264, C265 fixture only)
- tests: tests/test_c2_261.gd 

## C266 | claude2/C266-6762a034 @ 9a1d7fb88 (7 commits)
- C266 · Walk from first landing to a usable station with starter gear
- C267 · No-purchase path to the first meaningful automation option
- C268 · Return to Tidewell with one new upgrade and measure the same task
- C269 · Worst cold-world route when optional yards stay asleep
Result so far:
- C270 · Departure at the 45 % fixture with a launch interrupted by reload
SERIOUS candidate, pending the test below: C270 · currency/kit loss when the game closes during a new planet's arrival hop (new slot unsaved, profile already switched) · harness `c270.sh arrival`.
BLOCK STATUS: PARTIAL (C270 open: fix under test)
- tests: tests/test_c2_266.gd 

## C271 | claude2/C271-6762a034 @ 5634f54b3 (6 commits)
- C271–C275 · Anvil finish (Claude 2, Opus 5.5 lane)
- C271 · first affordable local purchase under a minimum arrival wallet — PASS (forced state on production calls)
- C272 · real finds required for first, middle and last base wake — RESULT (simulated ladder on production wake calls + native real-finder pay)
Result (Anvil, minimum wallet 1500 Parts, base finder cap):
- C273 · O030 finder change vs manual harvest, identical seeds — WIP
- C274 · late objectives actionable after optional earlier rewards — NOT STARTED
- C275 · final launch eligibility through partial and full restoration histories — NOT STARTED
BLOCK STATUS: PARTIAL (C273 WIP, C274, C275 open)
- tests: tests/test_c2_271.gd 

## C276 | claude2/C276-6762a034 @ fe1547ea4 (5 commits)
- C278 — Unprompted downtime before West Bank after early spending · RESULT (simulated result)
- C276 — Input-only novice route with deliberate wrong station visits · PARTIAL (harness built, no clean run yet)
Result so far: `novice.gd` drives the production opening with WalkOpening's real-input helpers (keys, mouse on price buttons, earned mode with no top-ups or teleports). Before each goal step it walks to every other usable start-yard station, presses E, backs out with Tab/Esc, and records any currency/purchase/flag/robot/step/carry change and whether the card, target and beam stayed put. `--c2-control` runs the same route without wrong visits. Earlier attempts failed in the harness, not the game: compile errors in run1/all2 (fixed in commits 21b7a9676 and b6d833a3e), and the control run (ctl2/ctl3) timed out at 209 s and 627 s with the opening stuck on `dump3` and `drive=saving`. That stall was not reduced. It may be the `--walk-opening=99999` Continue hand-over in `launch.gd`.
- C277 — Recovery when the player misses the first release notice · NOT STARTED
- C279 — Check every first-hour instruction against the action actually accepted · NOT STARTED (watch hook in novice.gd only)
- C280 — Replay a missed radio and map tutorial after a saved interruption · NOT STARTED
BLOCK STATUS: PARTIAL (C276, C277, C279, C280 open; C278 measured with simulated evidence)

## C281 | claude2/C281-6762a034 @ 69f921f63 (4 commits)
- C281 Earned backlog with fewer haulers than cleaners
- C282 Ownership of stacked bales after Lumi moves one
- C283 Clearance time after a second collector
- C284 Compacted loads identical across hub sleep
- C285 Earliest safe intervention
BLOCK STATUS: PARTIAL (C281, C284, C285 open)
- tests: tests/test_c2_282.gd tests/test_c2_283.gd tests/test_c2_285.gd 

## C286 | claude2/C286-6762a034 @ ff6053a1f (5 commits)
- C286 · Actual electronics and metal yields from matched pickup routes
- C287 · claim
- tests: tests/test_c2_286.gd tests/test_c2_287.gd tests/test_c2_288.gd tests/test_c2_289.gd 

## C291 | claude2/C291-6762a034 @ fd9783630 (6 commits)
- C291–C295 Optional companion rewards (Claude 2)
- C291 Trace untamed, fed and selected states across world reloads
- tests: tests/test_c2_291.gd tests/test_c2_292.gd tests/test_c2_295.gd 

## C296 | claude2/C296-6762a034 @ 1b473c261 (3 commits)
- C296–C300 · Archive continuity (Claude 2)
- C296 · Map every clue to a reachable physical collectible and archive key
- tests: tests/test_c2_296.gd tests/test_c2_297.gd 

## C301 | claude2/C301-6762a034 @ 2f3ea4cc3 (8 commits)
- C301 — Trace a complete station interaction without pointer injection
- C302 — Lose focus while choosing a build and resume on a different device
- C303 — Recover a remapped action after a modal closes on a flight tick
- C304 — Repeated confirm on the pad
- C305
BLOCK STATUS: PARTIAL (C304, C305 open)

## C306 | claude2/C306-6762a034 @ d8ca5306c (5 commits)
- C306 · Round-trip copied test profiles under spaces and non-ASCII directories
- C307 · Profile-name collisions under case and Unicode normalization
BLOCK STATUS: PARTIAL (C307 diff test open; C308, C309, C310 not started)
- tests: tests/test_c2_306.gd tests/test_c2_306_xdg.gd tests/test_c2_307.gd 

## C311 | claude2/C311-6762a034 @ 5ad13fba5 (4 commits)
- C311–C315 Long-session resource use
- C311 Record retained nodes after repeated hub transitions
Result: retained nodes after repeated hub transitions are all under `SphereJunkView` (+534 c1->c6, Node3D/MeshInstance3D/StaticBody3D/CollisionShape3D heaps and wrecks kept for cells passed over), the O053 item 4 mechanism, and they saturate as the route stops showing new cells (+341, +127, +1, +40, +28). Outside the junk view the tree is flat to within 5 nodes over 18 hops on a two-hub route; no static container rose (container_delta empty), no listener was added, nothing orphaned. The only non-junk change was `hub_purpose.gd` 8 -> 11 nodes at c6 (2 MeshInstance3D + 1 Node3D), one sample, classifier "noisy" (not a monotone climb). Two distinct far hubs per cycle (O053 used one), so this extends O053's single-route result; no new leak.
- C312 Separate cache growth from leaked object references over identical loops
Result so far: the census now audits every static/autoload container per entry: entries, entries naming a freed object ("dead": freed Object keys/values or instance-id ints whose object is gone), and RefCounted/Resource values held only by the container (refcount calibrated). `runner.gd cache_verdicts` classifies each container over identical loops: `cache` (saturating or flat), `leak` (dead entries rise), `leak (values held only here)` (entries and only-here values rise linearly), `leak?` (linear, nothing dead: check by hand), `noisy`. From the C311/C313 native runs (no audit): `Settings._text_binds` linear +2 per film replay (leak, the O053/O058 bind_text mechanism; see C313), `GameState.orbit`, `Audio._last_play/_last_take/_rep`, `GameState.world` saturating (caches). Evidence type: unit tests on hand-made containers and production classes (forced state); native story run (earned play via production calls).
- C313 Measure retained audio players after cancelling story playback
- C314 Count duplicate listeners after repeated world and title returns
- C315 Deliver a small repeatable growth benchmark with false-positive bounds
BLOCK STATUS: PARTIAL (C312 native run, C314, C315 open)
- tests: tests/test_c2_312.gd tests/test_c2_313.gd 

## C316 | claude2/C316-6762a034 @ ce0e33ec6 (5 commits)
- C316 Cross-index duplicate serious Opus and Fable claims by cause and SHA
- C317 Replay highest-risk unverified fix on its stated base
- C318 Critical tests still fail when their fix is removed
- C319 / C320
BLOCK STATUS: PARTIAL (C317 WIP, C318-C320 open)
- tests: tests/test_c2_316.gd 

