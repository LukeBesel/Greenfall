# Greenfall | Fable 5 queue

Lucas wants only Fable 5 family work for this pass. Use **Fable 5.2** if that is the Fable option Lucas selected. This is a usage preference. Model selection alone cannot guarantee a separate quota. Confirm the session and any workers use the intended Fable allowance with no fallback, paid overage or other model. If uncertain, stop and tell Lucas before running. No scheduled work. No automatic switching near a limit.

## Start here

Read AGENTS.md, docs/TASKS.md, docs/HANDOFF.md and the Mac walkthrough in docs/ROADMAP.md. Fetch LukeBesel/Greenfall branch **codex/planet-one** and record the exact starting SHA. Use its latest head containing 4c3e4c21. Ignore legacy queues, #98, old integration snapshots and PR #129 as starting points. Keep existing work intact. Target Verdance, including returning to it. Never use a player's saves. This list is a set of engineering assignments, not 100 confirmed bugs.

**Highest priority in order** — F001, F011, F021, F031, F041, F051, F061, F071, F081, F091. Start with F001. With verified Fable-only parallel capacity, split the first three among separate workers. Otherwise work serially. One owner per group. Advance down each group as capacity allows. Prefer a complete tested change over starting many. Skip a task already covered by equivalent evidence. If Claude already has a branch, compare its diff against this exact base before taking any code. Never merge an older branch wholesale.

## Prevent conflicts

- Isolate each group in a separate checkout on a new branch named fable/verdance-F001-<short-sha> or equivalent using the group's first ID. Keep each change independently reviewable. Push only your own branch and return its URL to Lucas. No merges, force pushes, releases, direct commits to shared branches, edits to CI or shared task lists.
- **Codex owns all visuals**, UI, HUD, Juno overlays and inputs, cameras, world rendering, models, shaders, art, lighting, map display, waypoint/guide drawing, scenes, localized text, menus, packaging and Mac builds. Leave these files untouched. Also leave existing tests, global autoloads, save format, shared data tables, engine config, story and goal definitions unchanged. Codex will integrate shared wiring and visual changes.
- Existing production edits are limited to files explicitly assigned in each group, and only for nonvisual logic. No other group can edit those files. All groups may create isolated code in systems/fable/fNNN/, tests/test_fable_NNN.gd, tools/fable/fNNN/ and docs/fable/FNNN.md using their own ID. Follow project conventions. Avoid new global classes. Use explicit preload paths. If real integration needs a reserved file, deliver a callable module exercised against actual game state and a small proposed diff as text in the task report. Identify the precise integration point and mark it pending. Do not leave a second unused system claimed as live.
- Preserve existing saves, earned unlocks and player choices. Verify zero and partial progress, Continue, and a second distinct case. Use real game logic, deterministic seeds and isolated profiles. Never weaken tests, silently substitute guessed prices or imply simulated play was a human walkthrough. For timing compare identical seeded workloads and hardware. Never commit generated logs, caches, screenshots of private data or binary saves.
- Each ID requires solving a difficult behavior or producing a decision backed by executable evidence. Reproduce the failure or quantify the tradeoff first. Fix the shared cause in your files, add regression coverage and run neighboring tests. If no defect is found, give the exact counterexample search and move on. For design changes keep tuning experiments behind a test harness until reviewed. A static audit, simple checklist or prose alone is insufficient.
- Report each finished ID immediately in your own thread with base SHA, branch, commit, changed paths, commands, pass/fail totals, before/after measurements, remaining risks and any integration diff. Stop cleanly before the Fable window expires. Do not wait for approvals between independent IDs.

## Engineering queue

### 1. Recursive Bot Fabricator | robots/fabricator/bot_fabricator.gd

- **F001** Build a transaction model for automatic hires. Interleave manual purchases, income, auto-start and Continue in every order around a tick. Prove one paid order yields one robot and reserves never go negative.
- **F002** Make repeated fabrication self-sustaining across 10 bases without draining the next story purchase. Compare throughput and longest starvation interval against the existing scheduler.
- **F003** Resolve competing crew slots when a prepaid job finishes during a manual hire or a Bay downgrade in a legacy save. Preserve the paid entitlement exactly once.
- **F004** Handle a destination that finishes its last dirty tile between dispatch and completion. Prove the result reassigns to reachable demand without double charging or teleporting an existing crew.
- **F005** Exercise all Fabricator levels through an upgrade mid-build, pause, save and restart. Preserve earned work and prevent instant completion or a second bonus.
- **F006** Bound recursive production when income hits several prices during a long frame. Compare fixed step, jitter and catch-up at identical elapsed time and verify no runaway loop.
- **F007** Design a demand estimator distinguishing idle haulers, reachable loose bales, in-flight jobs and full local crews. Beat a fixed cleaner-to-hauler ratio on three different layouts.
- **F008** Solve priority inversion when an expensive blocked order hides affordable automatic work. Preserve explicit user priorities and show eventual service under a bounded income trace.
- **F009** Invalidate cached site demand after construction, bridge repair and offscreen cleanup. Measure worst decision time and stale assignments before and after.
- **F010** Replay a long fabrication campaign with random interruptions, concurrent unlocks and exhausted local work. Find the shortest sequence that diverges from a reference ledger and fix it.

### 2. Verdance economy and pacing | isolated simulation and proposed tuning only

- **F011** Construct a closed-loop opening simulation using real sale, pickup, construction and unlock logic. Reconcile the reported five-minute first hire stall with the Bay grant. Model missed perfect presses and optional spending, without gifting resources.
- **F012** Fit the first 100 West Bank hexes to novice, active and automation-first behavior. Identify the longest gap lacking a meaningful affordable choice and test changes against the 210–300 active-minute departure target.
- **F013** Model same-seed manual hauling versus hiring the first driver with two active Scoopies and a moving queue. Track earnings, idle minutes, player trips and leftover work. Compare to the static 30-bale benchmark.
- **F014** Compute sustainable cleaner-to-driver ratios across travel distances and upgrade tiers. Find when a second driver beats another Scoopie and when it is a trap.
- **F015** Trace Parts and cube scarcity jointly over six bases. Detect cases where income explodes while the next required purchase remains Parts-starved and model a scanner-assisted alternative.
- **F016** Search for dominated Lumi upgrades by comparing time saved, new reachable materials and break-even before the next base. Produce a Pareto frontier and defensible cost curves.
- **F017** Check that the 10,000-cube sled stays optional yet useful. Model walk time saved versus delayed crew purchases and verify later level costs and grandfathered ownership.
- **F018** Stress the 15% gate across seeds with long detours, optional towns, and interrupted orders. Attribute delays separately to money, geography, bridge and drive prerequisites.
- **F019** Find self-locking combinations of voluntary spending, protected funds, automation and limited remaining junk. Provide reachable recovery actions without grant cheats.
- **F020** Build an event-driven pacing comparison that predicts idle stretches from actual goal transitions. Validate its estimates against the slower real game simulation and report model error.

### 3. Crew dispatch and continuity | robots/sphere/sphere_crew.gd

- **F021** Keep a whole cleaning group working adjacent to a completed patch even when other distant painted islands exist. Test multiple cleaners, adjacent and disconnected orders, and a manual override before the next tick.
- **F022** Prove zone completion is edge-connected and emitted once when two bots finish at once, a player clears the final tile, or the last connector is erased. Protect unrelated orders across reload.
- **F023** Replace distant idle choices with bounded outward expansion from the active settlement. Respect explicit paint, a named survey and inaccessible crossings. Measure travel waste and starvation.
- **F024** Preserve individual orders when crew counts change during dispatch. Reconcile role, hub and job ownership when one unit is sold, upgraded or reassigned.
- **F025** Detect claim leaks across full hoppers, inaccessible targets, abandoned jobs and disappearing pieces. Build an adversarial multi-robot replay with a bounded recovery time.
- **F026** Eliminate oscillation between equivalent jobs after every sale. Compare deterministic tie-breaking and hysteresis while preserving priority response.
- **F027** Reconcile Plant and Water orders when the underlying tile transitions twice between ticks or seeds run out. Resume untreated neighbors without reworking completed ground.
- **F028** Stress repeated zone splits and merges on thousands of painted cells. Reduce repeated flood fills while proving equality with a reference connectivity calculation.
- **F029** Measure and fix divergent worker behavior when switching between visible and far simulation midway through a priority job. Preserve position, inventory, progress and payout.
- **F030** Build a randomized invariant runner for mixed nine-base dispatch, early and repaired crossings, saves and crew upgrades. Minimize failing traces to reproducible cases.

### 4. Routing and dynamic obstacles | robots/sphere/bellford_route.gd and robots/sphere/sphere_obstacles.gd

- **F031** Compute reachable paths around dynamic machine footprints and narrow gaps for different robot sizes. Include newly placed machines and the final telescope replacement, and test swept segments rather than endpoints.
- **F032** Build a bridge routing oracle over both banks. Compare path choice with a shortest reachable reference, including incorrect straight-line shortcuts over water.
- **F033** Invalidate only affected paths when a yard changes while several units are in flight. Bound stale crossings and path recomputation cost under rapid construction.
- **F034** Handle a worker trapped inside a newly expanded footprint. Recover by the shortest safe exit without crossing another station or jumping to a distant zone.
- **F035** Probe loaded return traffic against outgoing cleaners at both Bellford ramps. Find a stable lane assignment with no head-on cycling or clipping through railings.
- **F036** Prove unreachable work across the broken bridge cannot preempt reachable near work, including a loaded return trip after Continue from an old layout.
- **F037** Test detours on steep terrain, curved shorelines and near-polar yard orientations. Avoid planar shortcuts that cut through the planet or change bank.
- **F038** Detect topological changes when repair completes while a route is held. Show previously unreachable demand becomes selectable without a restart.
- **F039** Stress spatial queries with clustered buildings across all Verdance bases. Benchmark worst route time and verify indexed results against brute-force geometry.
- **F040** Generate pathological narrow passages at varying physics steps and movement upgrades. Find the smallest clearance that prevents tunneling without trapping a valid crew.

### 5. Bale ownership and shore logistics | robots/sphere/sphere_bales.gd and automation/depot.gd for nonvisual behavior

- **F041** Resolve simultaneous Lumi pickup, Haul Bug pickup and scale intake for the same bale. Permute operation order and save boundaries, preserving value exactly once.
- **F042** Design overflow placement after all three shore rows fill. Keep bales dry, spaced, reachable and clear of both ramps under two Skimmers and intermittent hauling.
- **F043** Reconcile rendered loose bales with long-distance records during rapid site switching. Prove no duplicated or stranded bales when a camera transition interrupts adoption.
- **F044** Validate manual stacking and automatic delivery with mixed purity, bonuses and materials. Track each raw value through multiplier changes instead of comparing rounded wallet totals.
- **F045** Handle reload while a bale is moving between the press, a carrier and a scale. Find ownership gaps and prevent both invisible backlog and double rewards.
- **F046** Build a reachable pickup queue on concave banks where the nearest bale is across water. Compare actual round trips and blocked time against straight-line pickup.
- **F047** Protect cargo already on upgraded legacy drivers with more than the new cap. Unload existing contents once, then enforce the new limit on subsequent trips.
- **F048** Stress selling a large mixed batch while a base wakes and its multiplier changes. Determine and enforce one consistent transaction boundary.
- **F049** Reconcile out-of-order pickup cancellation, dropped cargo and a diverted driver when the scale becomes unavailable. No reserved bale should stay lost indefinitely.
- **F050** Measure recurring Skimmer and Dredger throughput on a saturated shore with varying driver ratios. Distinguish full storage from true path deadlock and demonstrate recovery.

### 6. Juno signal and command logic | isolated domain code only, Codex owns inputs and presentation

- **F051** Design a spherical signal mask with a small initial reach and earned expansions. Separate zoom from visibility. Prove hidden crews, targets and resource hints cannot leak through offscreen queries.
- **F052** Build a deterministic selection kernel with a single tile and wider earned footprints near five- and six-neighbor cells. Keep preview and committed IDs identical at coasts, bases and boundaries.
- **F053** Model individual bot orders as reversible transactions. Identify workers independently of clustered display dots and preserve the original job if the drop target is unreachable.
- **F054** Compute accessible command destinations by role, crossing state and signal. Return specific failure reasons and nearest reachable alternatives without silently moving a paint stroke.
- **F055** Create a local search algorithm for hidden Parts that narrows a small area as scanner skill grows. Check recall, false positives and avoidance of impossible targets inside structures.
- **F056** Compare signal propagation from Lumi alone with linked restored bases. Prevent chaining through undiscovered bases and prove a continuous path to eventual full-planet reach.
- **F057** Build a canonical region query returning measured membership, actionable work, completion, exclusion and progress for both banks and a second town. Reconcile overlapping survey and base boundaries.
- **F058** Create a spherical route simplifier for walkable street paths. Preserve junctions, bridge approaches and clearance while minimizing guide turns. Output world coordinates only.
- **F059** Develop deterministic assignment of a requested swarm to a connected footprint. Measure duplicate targets and excessive travel against nearest-first dispatch under mixed crew capabilities.
- **F060** Combine signal upgrades, reconnection after travel and simultaneous work orders in a state machine. Verify shrinking a test radius never destroys earned progress or reveals unexplored work.

### 7. Progression and recovery | isolated story-state models and integration proposals only

- **F061** Explore reachable quest states from a fresh crash through Garden Row. Produce a minimal deadlock or backward trip trace for any state lacking a reachable next action, including older repair flags.
- **F062** Model prerequisites for meaningful personal upgrades before the bridge. Evaluate gathering rate, capacity, scanner reach and cost. Prevent forced repurchases for players who upgraded early.
- **F063** Prove every bridge prompt is feasible from the same bank. Account for repair spending, hidden resources and old completion totals. Prevent a west-east-west objective sequence.
- **F064** Develop a route scheduler for the first six bases using actual footpath cost, discovered links, story dependencies and upgrade availability. Quantify reduced backtracking against current order.
- **F065** Reconcile persistent primary goals, optional Bot Bay invitations and timed discoveries through interruptions. Output one authoritative action and target, with recovery after the interruption.
- **F066** Test a player arriving at Garden Row out of sequence, before or after the first failed flight. Preserve the lift coil, story order, return travel and single reward.
- **F067** Build a systematic reachability search for an early rocket attempt with a missing component. Verify the next destination teaches the deficiency and a recovery path exists after Continue.
- **F068** Check launch eligibility at the exact integer threshold around 15% with required drive and main-base conditions. Prove eligibility remains stable after reload and return.
- **F069** Derive a tutorial dependency graph for Juno, music, commands, scanning, inventory, Bay and Codex. Simulate out-of-order unlocks and interruptions without creating a tutorial backlog.
- **F070** Stress a player who misses all temporary dialogue and uses only persisted actions. Identify any state requiring remembered instructions or guessing an action and propose shared recovery logic.

### 8. Offline work and save fidelity | planet/sphere/sphere_crew_sim.gd only, separate replay tools

- **F071** Build a differential replay of live, distant and offline cleanup over identical seeded work. Reconcile income, cells, unfinished tasks and crew position at every mode change.
- **F072** Compare a single long absence with many short resumes across the same elapsed time. Detect duplicated income, repeated first-time unlocks and fractional work loss.
- **F073** Test backward clock jumps, daylight transitions, sleep and large elapsed intervals. Bound credited time without penalizing valid elapsed progress or generating free money.
- **F074** Reconstruct pre-patch orders with partial painted zones, old bank flags and an overloaded hauler. Ensure conversion is idempotent using copied fixtures only.
- **F075** Model background manufacturing and active crew income together. Identify races when one proceeds while the other waits for a protected purchase or full capacity.
- **F076** Simulate two independent save slots alternating during automatic work. Detect global singleton state leaking crew, wallet or unlocks across loads and provide a precise integration fix.
- **F077** Replay saves immediately before and after a final section clear. Prove the completion reward, queued notice and next assignment each happen once.
- **F078** Exercise a long absence with depleted water work, exhausted seeds and distant unbuilt bases. Ensure work respects prerequisites and full sites cannot steal cycles.
- **F079** Build a bounded performance model for a fully staffed Verdance Continue. Replace repeated global scans with equivalent event-based advancement where measurements justify it.
- **F080** Generate deterministic interruptions at every crew record transition and minimize divergent traces across two save generations. Assert no asset, worker or currency is created or lost.

### 9. Resource discovery and rewards | systems/hex_salvage.gd and systems/campaign_parts.gd for nonvisual behavior

- **F081** Measure the attainable Parts supply before each early crew purchase across seeds. Design a bounded scarcity remedy preserving the advantage of manual searches over passive cleanup.
- **F082** Resolve simultaneous robot clearing and player discovery of the same hidden Part. Preserve its reward exactly once and leave a discoverable fallback when geometry changes.
- **F083** Build a scanner-bot prototype as an isolated alternative to unlocking Skimmer next. Compare Parts yield, player activity, crew-slot cost and water progression lockouts.
- **F084** Audit generated Part sites against walking clearance and pickup range. Deterministically relocate impossible placements within their region without reshuffling earned finds.
- **F085** Derive a pity mechanism for unlucky scanner streaks using existing persisted progress. Test save rerolls, early windfalls and repeated visits across a wide seed sample.
- **F086** Trace every Parts sink around Fabricator, bridge and first rocket purchases. Prove a player can recover after spending freely and still afford at least one meaningful next step.
- **F087** Model discovery rewards under high crew automation. Prevent an unattended sweep from permanently removing a unique manual find or duplicating it on a new chunk load.
- **F088** Compare economy effects of proximity pickup and focused scanner retrieval at every reach upgrade. Keep scan skill useful without requiring a digging action.
- **F089** Build a deterministic distribution for collectible paint finds along explorable routes. Avoid inaccessible water, compulsory detours, duplicate-only streaks and conflicts with CDs. Domain model only, Codex owns Locker and appearance.
- **F090** Construct a seed replay that accounts for all spawned, claimed and unclaimed discoveries after a return trip. Compare regenerated chunks with the original persistent ledger.

### 10. Performance and integration risks | isolated profilers, executable reproductions and candidate patches only

- **F091** Isolate the longest Verdance build stall using stage timings and CPU versus wall time. Prototype a resumable partition and verify identical generated cell, landmark and route hashes.
- **F092** Compare first launch, Continue and a second fresh profile using the same game build. Attribute main-thread asset work to specific call chains. Distinguish cache warmth from actual improvement.
- **F093** Find frame spikes when a crew completes several connected patches simultaneously. Compare allocation, signal fan-out and HUD refresh cost using controlled workload replay.
- **F094** Instrument near and far crew simulation independently while moving through a dense yard. Report median, p95, p99 and worst tick. Demonstrate a bounded improvement on the same seed.
- **F095** Find nondeterministic failures in walk_home by replaying manual sales against robot income at different scheduling offsets. Propose a state-based invariant without loosening expected payouts.
- **F096** Build a reference trace for input held across focus loss, Command, menu, landing and camera transitions. Distinguish lost release events from persisted gameplay state and reproduce without native input injection.
- **F097** Stress Juno map costs over thousands of painted tiles and multiple visible crews. Separate geometry, projection and clustering costs and prototype an equivalent bounded query.
- **F098** Compare full scene rebuild and incremental activation after clearing the last block of a town. Detect leftover collision, duplicate interactions and retained nodes through repeated unloads.
- **F099** Exercise a synthetic Mac-like variable frame cadence during the intro and handoff to movement. Prove event order, one crash sound and one control handoff. Clearly distinguish this from native Mac measurements.
- **F100** Reproduce cross-branch risks from PRs 140, 143 and 147 against the current branch. Build targeted differential probes for changed story flags, site reach or timing. Provide a minimal compatible patch per verified issue without merging.
