# Greenfall | Claude 2 engineering lab

Read this file on origin/codex/opus-brief-6762a034. Claude 2 has its own queue, status and branches. Leave Claude 1's O001–O240 and all F numbers alone. Codex integrates and owns visuals, game files, controls, maps, builds and Steam. No design work, release, merging, schedules, external messages, purchases, automatic model switching or paid overage. Use only the selected account and model. Fable blocks require Fable 5.2 for every worker. Opus blocks use Opus 5.5. If the specified model is unavailable, checkpoint and stop that lane. Never assume access to another account.

## Start here

1. Read AGENTS.md, docs/HANDOFF.md and docs/LUCAS_PLAN.md at 6762a03497ed4ea6f291029ba11f03225b569f63 (Godot 4.7.2). Fetch the brief separately. Read docs/OPUS_REPLY.md for decisions only. Production base stays pinned. Local recovery changes are absent, including the new sweeper. Model local 15/25/35/45% gates in isolated fixtures alongside pinned defaults. Preserve historical unlocks. Lumi and one dedicated finder can collect Parts from junk. No digging. Timed Bay jobs require manual release. No importing deleted worlds. 
2. Fetch origin/claude2/*, origin/opus/*, origin/fable/* and relevant claude branches. Check by topic and ID. Cite matching branch and SHA, reuse evidence, skip duplicates, log the remaining gap. A newer fix in a disposable copy is an experiment. Report absent dependencies and move on. Never assume work on another branch shipped.
3. One coordinator per account. Allocate one worker per five-ID block in order below, starting with the first ID, then finish the block. For Opus start C261, C266, C271, C276, C281, C286. For Fable start C201, C206, C211, C216, C221, C226. Parallelize only within available resources. Each worker owns one branch per block from the exact production base, e.g. claude2/C201-6762a034. Before coding create the branch with a claim at docs/claude2/C201.md and push normally. On collision fetch and skip, never force push. Add each ID's claim before starting it. Preserve interrupted work. Only resume your own recorded claims.
4. New files only in docs/claude2/CNNN.md, tests/test_c2_NNN.gd, tools/claude2/cNNN/ and systems/claude2/cNNN/. Use private XDG folders and isolated copies, deterministic seeds, fake clocks and offline service doubles. No real saves, Steam calls, music downloads, expensive exports, binary logs or secrets. Put proposed integration diffs in the report only. Test the diff on a disposable copy. Run godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_c2_NNN.gd -gexit plus relevant neighbors and inspect script errors. Report engine, platform, seed, base, branch, commands, tested commit, actual denominators, timings, failure trace, risks and integration needs. Separate earned play, forced states, simulated results and native evidence. Never call a simulation a playthrough.
5. Coordinator alone appends docs/claude2/STATUS.md on claude2/status-6762a034 from the pinned base. Push normal commits there at first claim, hourly during active work, at serious findings and before stopping. Include UTC, ID, owner, branch, SHA, evidence, blockers, next step. Fetch this brief and docs/CLAUDE2_REPLY.md if present on the brief branch before switching blocks and at active hourly checks. No waiting for replies. No timers or background schedules. No outside branches may be written. Stop before usage runs out.

## Evidence standard

Start from production calls. For each block build on the previous cases with one compact, reusable harness. For every failing case reduce the trace, add a failing test, propose the smallest safe change and rerun before and after. For performance use warmed and cold samples separately with median, p95, peak and sample count. For model checking report explored states, coverage and bounds. Never spend a block rewriting tests that already exist.

## Fable 5.2 only | adversarial simulation and optimization

### Interrupted payment chains

- C201 Replay O029 double interruption with O011 quarantine applied.
- C202 Enumerate slot, temp, backup and profile write orders after spending.
- C203 Prove a second cancellation cannot resurrect spent balances.
- C204 Cross simultaneous drive purchase and first kit receipt.
- C205 Minimize failures against an independent transaction ledger across five planets.

### Unreachable cleanup proof

- C206 Build a reachability oracle from actual motor dimensions on stranded parcels.
- C207 Sweep all known O031 rejected placements under the corrected sampler.
- C208 Find cases where jumpable geometry still blocks tool line of sight.
- C209 Compare streamed and cold collision geometry at boundary cells.
- C210 Return smallest physically unreachable case per world plus coverage map as text.

### Economy strategy search

- C211 Fit a purchase-search model to O028 measured rates.
- C212 Find dominated upgrades including Compactor Pressure with full bag costs.
- C213 Optimize first Mk VI with zero optional base wakes versus one wake.
- C214 Bound finder bottlenecks over plausible travel and play rates.
- C215 Replay cheapest feasible path and one greedy novice path through production purchases.

### Crew logistics optimization

- C216 Construct a time-expanded network of real pickup and delivery candidates.
- C217 Measure avoidable empty journeys relative to a small exact solver.
- C218 Minimize starvation when O027 painted targets outrun haulers.
- C219 Measure fairness bound when every base competes for a final bale.
- C220 Compare constrained assignment and live heuristics on identical ledgers.

### Planet topology stress

- C221 Generate adversarial pentagon seams around site boundaries.
- C222 Cross-check spherical ring distances with exhaustive shortest paths.
- C223 Detect duplicated ownership under rotation of the seed.
- C224 Find disconnected shoreline fragments with no eligible home skimmer.
- C225 Prove final count invariance under changing stream order.

### Restoration state replay

- C226 Capture a canonical per-cell transition log with crew and player contention.
- C227 Replay the log split at every restoration stage.
- C228 Compare sparse and eagerly materialized fields after skips.
- C229 Audit noncommuting cleanup, plant and weather operations.
- C230 Provide minimal counterexamples and deterministic replay hash breakdown.

### Save schema differential

- C231 Infer required fields from production loads and write projections.
- C232 Generate minimal valid historical fixtures for every migration branch.
- C233 Detect accepted partial dictionaries that silently reset progression.
- C234 Test migration idempotence through three consecutive round trips.
- C235 Shrink incompatible combinations to a single-field regression corpus.

### Timing model

- C236 Derive a reference timeline for paused and scaled world clocks.
- C237 Compare identical elapsed time partitioned into jittered frames.
- C238 Explore boundary ticks during flight, manual release and crew arrival.
- C239 Measure compounded drift over simulated long careers.
- C240 Validate bounded catch-up without paying or processing work twice.

### Streaming pressure

- C241 Replay alternating near and far LOD requests on a fixed orbit.
- C242 Bound queued memory when the camera repeatedly crosses antipodes.
- C243 Differentially test invalidation of obsolete build results.
- C244 Find the costliest sequence of unload, reload and region repairs.
- C245 Prototype budgeted cancellation in isolation and verify final geometry counts.

### Upgrade interaction graph

- C246 Extract stat consumers and all sources of additive or multiplicative effects.
- C247 Find pairs whose application order changes effective power.
- C248 Compare cap behavior before and after remote earnings.
- C249 Find legacy saves where travel drops a higher fitted tier.
- C250 Quantify worst meaningful gain per cost and validate outliers in live actions.

### Campaign dependency proof

- C251 Encode prerequisite edges from actual goals, flags and inventories.
- C252 Identify cycles reachable only after skipping optional dialogue.
- C253 Probe whether historical gate credit bypasses a required tool.
- C254 Solve shortest route to the ending without optional rewards.
- C255 Verify witnesses on production predicates and report unsatisfied assumptions.

### Combined crash replay

- C256 Build a cross-branch manifest of accepted fixes and exact dependency order.
- C257 Replay pairwise interactions of the three most serious wallet diffs.
- C258 Exercise mixed migration and game-version rollbacks on copied fixtures.
- C259 Stress two consecutive faults followed by three different resume entry points.
- C260 Deliver a minimized re-runnable acceptance suite and residual risk ranking.

## Opus 5.5 only | earned play, systems verification and integration evidence

### Tidewell earned route

- C261 Measure time and local clears between 14 and 15 percent from an earned checkpoint.
- C262 Compare manual cleanup against waking another reachable base.
- C263 Record time from full bag to sale when hundreds of bales wait.
- C264 Trace new actions available at 15, 20, 25 and 30 percent with 35 fixture.
- C265 Verify Rime transition and immediate safe return without a second grant.

### Rime recovery

- C266 Walk from first landing to a usable station with starter gear.
- C267 Measure no-purchase path to the first meaningful automation option.
- C268 Return to Tidewell with one new upgrade and measure the same task.
- C269 Find worst cold-world route when optional yards stay asleep.
- C270 Repeat departure at 45 percent fixture with a launch interrupted by reload.

### Anvil finish

- C271 Trace the first affordable local purchase under a minimum arrival wallet.
- C272 Count real finds required for first, middle and last base wake.
- C273 Compare O030 finder change against manual harvest with identical seeds.
- C274 Verify every late objective remains actionable after optional earlier rewards.
- C275 Walk final launch eligibility through both partial and full restoration histories.

### Fresh account friction

- C276 Run an input-only novice route with deliberate wrong station visits.
- C277 Test recovery when the player misses the first release notice.
- C278 Measure unprompted downtime before West Bank after early spending.
- C279 Check every first-hour instruction against the action actually accepted.
- C280 Replay a missed radio and map tutorial after a saved interruption.

### Crew salvage backlog

- C281 Build an earned backlog with fewer haulers than cleaners.
- C282 Trace ownership of stacked bales after Lumi manually moves one.
- C283 Measure clearance time after activating a second collector.
- C284 Verify compacted loads return identical earnings across hub sleep.
- C285 Identify earliest safe intervention when backlog grows without bound.

### Parts economy

- C286 Measure actual electronics and metal yields from matched pickup routes.
- C287 Test that crew cleaning cannot silently burn all future finder opportunities.
- C288 Audit finder pickup after Lumi touches the same piece first.
- C289 Compare cost recovery of scanner investments under latest no-dig decisions.
- C290 Identify any mandatory purchase whose eligible source can be exhausted.

### Optional companion rewards

- C291 Trace untamed, fed and selected states across world reloads.
- C292 Verify duplicate treats cannot consume inventory twice.
- C293 Probe whether an inactive companion keeps any gameplay bonus.
- C294 Exercise duplicate cosmetic IDs across pets and robot inventories.
- C295 Prove missing optional content never blocks a required objective.

### Archive continuity

- C296 Map every clue to a reachable physical collectible and archive key.
- C297 Verify pickup persistence through reboot before a toast closes.
- C298 Test one-use disc consumption across interrupted transitions with silent mocks.
- C299 Check unlocked random playlist behavior after migrating empty libraries.
- C300 Audit final archive gaps after an ending replay without online access.

### Controller-only progression

- C301 Trace a complete station interaction without pointer injection.
- C302 Lose focus while choosing a build and resume on a different device.
- C303 Recover a remapped action after a modal closes on a flight tick.
- C304 Exercise repeated confirm input over a reward and a purchase in succession.
- C305 Report shortest input sequence to any unrecoverable focus state.

### Save-folder portability

- C306 Round-trip copied test profiles under spaces and non-ASCII directories.
- C307 Test profile-name collisions under case and Unicode normalization.
- C308 Simulate denied temporary rename during profile switching.
- C309 Compare backup rotation under read-only and partial folder mocks.
- C310 Build offline migration fixtures for different machine clock offsets.

### Long-session resource use

- C311 Record retained nodes after repeated hub transitions.
- C312 Separate cache growth from leaked object references over identical loops.
- C313 Measure retained audio players after cancelling story playback.
- C314 Count duplicate listeners after repeated world and title returns.
- C315 Deliver a small repeatable growth benchmark with false-positive bounds.

### Release evidence audit

- C316 Cross-index duplicate serious Opus and Fable claims by cause and SHA.
- C317 Replay highest-risk unverified fix on its stated base.
- C318 Check tests still fail when each critical fix is removed independently.
- C319 List missing native checks and exact reproduction commands for Codex.
- C320 Produce a ranked handoff separating verified, stale, blocked and unrun cases.

## Parallel operation before reset

All 24 groups are independent at launch. Run up to twelve owners per model lane concurrently where available. One account coordinator owns the status file. If lanes are started in separate chats the Fable lead writes only its own claude2/fable-status-6762a034 branch and docs/claude2/FABLE_STATUS.md. The Opus lead aggregates both into STATUS.md. Start a new independent group whenever a worker frees up. Batch compatible tests and share read-only evidence. Limit simultaneous Godot processes to available RAM. Use spare workers for independent counterexamples and test reduction within their assigned group. Prioritize helpful tested work, avoid redundant runs, stop a depleted lane and hand off before reset. No purchase or overage authorized.
