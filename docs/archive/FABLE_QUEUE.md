# Greenfall | Fable 5 queue

Lucas wants only Fable 5 family work for this pass. Use **Fable 5.2** if that is the Fable option Lucas selected. This is a usage preference. Model selection alone cannot guarantee a separate quota. Confirm the session and any workers use the intended Fable allowance with no fallback, paid overage or other model. If uncertain, stop and tell Lucas before running. No scheduled work. No automatic switching near a limit.

## Start here

Read AGENTS.md, docs/TASKS.md, docs/archive/HANDOFF.md and the Mac walkthrough in docs/archive/ROADMAP.md. Fetch LukeBesel/Greenfall branch **codex/planet-one** and record the exact starting SHA. Use its latest head containing 4c3e4c21. Ignore legacy queues, #98, old integration snapshots and PR #129 as starting points. Keep existing work intact. Target Verdance, including returning to it. Never use a player's saves. This list is a set of engineering assignments, not confirmed bugs.

**Start with wave three below (F161–F240).** Finish current claims first.

**Original wave priority in order** — F001, F011, F021, F031, F041, F051, F061, F071, F081, F091. Start with F001. With verified Fable-only parallel capacity, split the first three among separate workers. Otherwise work serially. One owner per group. Advance down each group as capacity allows. Prefer a complete tested change over starting many. Skip a task already covered by equivalent evidence. If Claude already has a branch, compare its diff against this exact base before taking any code. Never merge an older branch wholesale.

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

## Wave two · F101–F160 · Fable only

Start F106, F101, F146, F158 and F111 first on fresh branches from the latest codex/planet-one. Finish or checkpoint existing claims first. One worker per group, serial within each group. F158 leads its group. Other groups start with their first ID. Compare any nearby F001–100 work before starting and skip equivalent evidence.

All 60 tasks are isolated. Only create new ID-specific files under the four allowed paths above. No edits to existing files in this wave. No shared wiring, merges, builds for distribution or changes to Codex files. For proposed features use isolated prototypes against real state and explicitly identify missing integration. Include executable regression fixtures and exact reproduction commands with base and branch SHA. For each comparison hold seed and input constant and report a counterexample or a measured bound. Send results to Lucas in your own thread. Follow the usage and reporting rules above.

### F101–F105 · Manual Bot Bay and automatic builder

- **F101** Model all simultaneous release, builder purchase and last-slot events with a ready manual order. Prove the paid robot always has a berth.
- **F102** Replay the 60 second build across pause, map, workshop and landing clocks. Compare 30, 60 and irregular frame sequences at 59.99 s.
- **F103** Force a departing player to switch yards on the completion tick. Prove only the paying bay can release that serial.
- **F104** Generate repeated interaction bursts crossing ready and release. Bound accepted activations by unique finished orders even after reopening the panel.
- **F105** Derive a deadlock-free wake policy when an unattended finished bot occupies the last slot. Compare throughput to unconditional auto-release without changing manual consent.

### F106–F110 · Neighbor cleanup versus explicit orders

- **F106** Reproduce the 20–30 minute remote painted-job wait under STAY_RINGS. Prototype bounded service with mixed and lone crews, report p95 wait and wasted distance.
- **F107** Inject a new player order one frame after local continuation starts. Distinguish current loads from unstarted claims and bound preemption latency.
- **F108** Split overlapping painted islands by clearing a connecting tile mid-job. Prove exactly one completion per intended group across reload.
- **F109** Measure crew clumping on serpentine blocks versus compact areas at equal debris weight. Implement a work-spreading policy and quantify lost hauling time.
- **F110** Compare one urgent order behind a broken bridge with reachable lower priority work. Require immediate reconsideration after repair without idle loops.

### F111–F115 · Skimmer shoreline work

Use the real skim role only. No planting robots, seed economy or new water roles. No early Parts bonuses in any group.

- **F111** Reproduce completion of a painted inlet when the remaining marked tiles are land. Test release into adjacent unmarked water without crossing dry ground.
- **F112** Find a reachable drop point under changing shore occupancy. Measure travel and stall time when the closest beach fills mid-trip.
- **F113** Replay a Skimmer unloading as its coast streams out. Check both cargo and pickup ownership through reactivation.
- **F114** Prototype joint allocation of several Skimmers to disconnected coves. Compare wasted revisits and starvation to current behavior.
- **F115** Prove exhausted lakes stop requesting new assignments and wake only on reachable work or changed orders. Profile idle cost across lake sizes.

### F116–F120 · Scanner and active exploration

- **F116** Optimize scan clues using reachable walking distance around obstacles. Compare false hot readings across walls and water against direct distance.
- **F117** Infer minimum search effort for a child following only stronger readings. Generate examples of local maxima and prove a deterministic escape cue.
- **F118** Test if rapid scanning across overlapping rare and ordinary signals oscillates. Build target hysteresis with immediate release on pickup or expiry.
- **F119** Replay the final seconds of a rare signal across pause, pickup and Continue. Check reward, expiry and hint state agree in every ordering.
- **F120** Generate an optimal personal scanner upgrade path under actual prices. Compare time to next bot with passive cleanup and identify strictly dominated upgrades.

### F121–F125 · Recovery and district accounting

- **F121** Identify seam hexes shared by two yards. Reconcile section, yard and planetary recovery against an independently enumerated union.
- **F122** Simulate completing a major neighborhood before its restoration triggers load. Prove delayed activation catches up once regardless of visit order.
- **F123** Check connected wildlife habitat after a narrow restored corridor joins two isolated patches. Prevent single-tile spawning and quantify eligible area.
- **F124** Build a shoreline restoration oracle separating aquatic trash, dry trash and inaccessible decoration. Measure false green tiles under actual seeds.
- **F125** Stress section completion when the last heavy piece cannot be lifted by the current crew. Derive a reachable fallback job without granting false credit.

### F126–F130 · Travel and recovery

- **F126** Exhaust launch payment versus interrupted boarding and duplicate destination selection. Prove exactly one charge per successful flight.
- **F127** Test returning from an unlocked yard with zero money, a full chest and no reachable parts. Search for a guaranteed route home without debug grants.
- **F128** Generate safe landing offsets when a pod footprint overlaps new machinery or a carried bale. Respect collision and usable exit space.
- **F129** Permute pod arrival, objective completion and crew income on one tick. Verify hub identity and unlocked return route after resuming.
- **F130** Compare return-to-Verdance snapshots after repeated short hops. Check prior base upgrades, outstanding jobs and exploration progress for drift.

### F131–F135 · CD collection and playback rights

- **F131** Model a broken disc started then interrupted by travel or another track. Prove pause/resume cannot create a second play or consume twice.
- **F132** Exercise a broken and intact copy of the same song in both discovery orders. Prevent a consumed copy from locking permanent playback.
- **F133** Generate a no-repeat shuffle policy for a changing collection with one-use tracks. Prove it never auto-consumes a broken disc without consent.
- **F134** Replay first-CD discovery while a story line, menu and existing song overlap. Verify one ownership event and a truthful playback status.
- **F135** Measure time to three distinct playable songs over varied opening routes. Derive the smallest placement change preserving exploration.

### F136–F140 · Paint discovery and earned inventory

- **F136** Construct a stable paint placement sampler independent of streamed chunk order. Compare collectible IDs across opposite traversal and reload.
- **F137** Prove all starter routes reach an earnable paint without crossing the locked bridge. Exclude placements inside machines and roofs.
- **F138** Model simultaneous paint discovery and crew clearing of its host cell. Preserve unclaimed collectibles and prevent duplicate ownership.
- **F139** Check ownership mapping after a worker changes yard or model tier. Ensure individual paint choices survive reorder without bleeding into another unit.
- **F140** Derive duplicate protection for late paint sets with uneven rarity. Quantify median and tail completion times without forcing early completion.

### F141–F145 · Incinerator and delivery

- **F141** Prototype a bounded powered intake queue for simultaneous manual throws and automatic drops. Prove mass and payout conservation through saturation.
- **F142** Simulate power interruption during intake, processing and payout. Derive restart semantics that never duplicate a batch or strand the player.
- **F143** Stress a ricocheting bale crossing the intake volume multiple times. Use swept collision fixtures to separate accepted throws from grazing misses.
- **F144** Compare queue discipline under large bot convoys and occasional player deliveries. Bound manual wait without starving the oldest hauler.
- **F145** Find feedback loops between sale-funded upgrades, processing capacity and automatic purchases. Produce stable throughput curves under burst demand.

### F146–F150 · Navigation correctness

- **F146** Build a dry-route oracle from every starter bank edge to the Garden Row service lane. Identify starts where local turns cycle or lead to water.
- **F147** Compare recommended turn sequences at walking and boosted speeds across the ramp. Detect reversals caused by overshooting successive bends.
- **F148** Search for routes where a distance decreases while walking into a cul-de-sac. Compute a path-distance alternative with bounded update cost.
- **F149** Generate homeward paths after leaving the road midway in both directions. Verify the nearest accessible base versus the last active station.
- **F150** Run cross-section destination matching when a named area straddles the command radius. Verify partial coverage never leaks hidden workers or loses the objective.

### F151–F155 · Save compatibility under combined features

- **F151** Generate legacy profiles containing partially built bays, old hauler capacities and unresolved orders. Compare two migration passes for idempotence.
- **F152** Model incomplete writes between user identity creation and the intro. Prove a retry cannot overwrite a different occupied slot.
- **F153** Stress a single resume with a ready robot, spent disc, pending paint and active zone. Minimize any order-dependent discrepancy.
- **F154** Differentially replay duplicate worker identifiers from imported legacy rosters. Recover orders without cloning balances or cosmetics.
- **F155** Simulate storage failure during a reward and immediately retry in an isolated directory. Verify the last recoverable checkpoint remains consistent.

### F156–F160 · Long-session reliability

- **F156** Measure node and reference retention after repeated real hub returns with command selection and music active. Attribute monotonically growing owners.
- **F157** Construct a deterministic reducer for divergent crew simulation traces. Demonstrate shrinking a seeded failure while preserving its first differing event.
- **F158** Stress asynchronous detour snapshots when a robot is sold, unloaded or reassigned. Prove stale results never steer a replacement.
- **F159** Quantify worst-case scheduling budgets when completion, discovery and activation happen in the same frame. Prototype bounded deferral preserving event order.
- **F160** Replay a full active Verdance economy with manual build waits, scarce parts, scanner detours and local-first dispatch combined. Report median and tails to 15% versus 3.5–5 hours, isolating the largest delay.

## Wave three · F161–F240 · Fable 5.2 only

Use the current codex/planet-one containing 440020e1. Follow Start here and Prevent conflicts. For this wave create only new files in the four ID-specific paths above. Keep Steam, saves, CI, builds, input, HUD, map, event code and all other existing files untouched. Test production behavior with isolated fixtures and fake services. Deliver runnable reproductions, measured candidate solutions and integration diffs in your report. Do not use real accounts, cloud files or paid services. Separate native evidence from simulations.

Take F191, F176, F161, F231, F201 and F206 first. Then F236, F171, F186, F196, F211, F216, F181, F166, F221 and F226. One worker per five-ID group, serial within a group. Check remote branches and reports across all prior waves for equivalent coverage. Skip duplicates and already claimed work. Only report confirmed results.

Lucas wants optional signals discoverable in Juno without routine compass clutter. Explicitly selected paths win collisions, otherwise prefer the closer contact. Codex owns implementation and visual verification.

### F161–F165 · Desktop save interchange

- **F161** Replay a Mac → Windows → Mac profile transfer with conflicting slot timestamps and disjoint unlocks. Build a loss detector comparing recoverable player choices.
- **F162** Fault-inject partial Steam reads, stale size reports and timeouts during profile enumeration. Identify any write that destroys a newer unseen slot.
- **F163** Model simultaneous offline edits on two devices with clock skew up to 24 hours. Compare conservative conflict policies by lost progress and false alarms.
- **F164** Prove round, legacy, demo and full saves stay isolated across prefix adoption and repeated sign-in under two fake accounts.
- **F165** Test interrupted transfer followed by disk exhaustion during backup rotation. Recover the last valid payload byte-for-byte in an isolated sandbox.

### F166–F170 · Windows and Mac portability

- **F166** Run a case-sensitive export dependency trace for actual Verdance resources. Emulate insensitive aliases, including dynamic paths, and minimize unresolved chains.
- **F167** Round-trip player names with composed accents, emoji and Windows reserved filenames through actual saves and generated display data. Detect truncation and path leakage.
- **F168** Compare deterministic terrain and reward IDs under randomized directory iteration orders and differing local decimal separators.
- **F169** Reproduce path handling under long Windows home paths and decomposed Mac folder names using a virtual filesystem. Test profile migration and restoration.
- **F170** Simulate platform time source changes during sleep and wake. Bound missed or doubled fabrication time across large wall-clock jumps.

### F171–F175 · Night Ferry expedition

- **F171** Find seeds where all three real Night Ferry pickups cannot be collected on foot. Certify reachable dry approach points from both ends of the trail.
- **F172** Generate permutations of the ferry finds, USB and ongoing signal. Verify each reward survives Continue and is granted once across old and new flags.
- **F173** Compare direct-to-Garden and deliberate exploration routes using measured traversal, detour costs and reward timing. Identify dominant or pointless detours.
- **F174** Analyze route hints against player visibility at each signal tier. Detect circular dependencies where a clue requires its own reward to discover.
- **F175** Search for streaming boundaries that duplicate or despawn ferry finds during a fast sled pass. Replay the smallest failure at three physics rates.

### F176–F180 · Juno orders and priorities

- **F176** Reproduce the reported 20–30 minute delay for distant painted orders after completion. Compare preemptive and bounded local work against actual dispatcher traces.
- **F177** Build a priority arbitration prototype for drag orders, area paint, story districts and autonomous work. Prove a direct order survives concurrent reassignment.
- **F178** Find disconnected dirty islands that keep a touching order alive indefinitely. Derive a completion rule that preserves reachable unfinished work.
- **F179** Replay simultaneous order edits as signal expands or contracts with Lumi in motion. Ensure invalid targets cannot silently replace a valid order.
- **F180** Quantify crew churn when player steering repeatedly crosses boundaries. Compare minimum commitments without delaying intentional redirection.

### F181–F185 · First-hour exploration economy

- **F181** Model alternate first-hour paths that trade manual finds for scanner investment. Identify the earliest point where ignoring Lumi upgrades always dominates.
- **F182** Calculate affordable paths to a useful first upgrade before the first Scoopie under bottom-decile gear finds, without granting free currency.
- **F183** Measure how the Night Ferry bonus changes scanner payback across low and high density areas. Detect compounding loops that trivialize gear scarcity.
- **F184** Optimize a cleaner-heavy opening under actual station caps and timed releases. Compare idle minutes against four haulers and five cleaners.
- **F185** Replay legitimate early 10,000-cube sled purchases and quantify which story beats can be skipped, preserving player freedom to explore.

### F186–F190 · Scrap beetles

- **F186** Stress simultaneous scoop, throw, CD discovery and beetle resolution. Prove free projectiles cannot consume held cargo or yield sale income.
- **F187** Trace beetle rewards through cell unload, save, reload and repeated approach from the opposite side. Bound farming per encounter.
- **F188** Search procedural spawn candidates for unreachable, submerged or enclosed encounters using the actual globe and nearest playable surface.
- **F189** Derive a two-hit targeting tolerance from recorded approach trajectories across frame rates. Quantify false captures of unrelated nearby items.
- **F190** Verify optional encounters never gate section restoration or count toward mandatory junk. Minimize failures involving the final dirty cell.

### F191–F195 · Fabricator production chains

- **F191** Model-check mutually funding auto-builders under income bursts and tier changes. Enforce finite production and per-base reserves across all orderings.
- **F192** Simulate two builders competing for the last role slot while a completed manual build waits for release. Prove the reserved slot remains claimable.
- **F193** Compare one-minute manual fabrication with upgrade-driven throughput under interrupted station access. Find upgrade tiers with no measurable benefit.
- **F194** Construct deadlock traces involving missing gear, blocked haulers and full build slots. Prototype recovery preserving spending limits and queued intent.
- **F195** Verify immediately withdrawing a newly released worker cannot bootstrap a refund or duplicate a builder job through Continue.

### F196–F200 · Bridge and district sequence

- **F196** Run paired old-profile and fresh-profile walks with identical cleanup. Assert the promised old threshold survives while fresh profiles finish west first.
- **F197** Generate bank transitions with crew finishing the last block during repair interaction. Detect lost credit or double payment.
- **F198** Search for inaccessible mandatory west blocks after base expansion and construction. Measure reachable surplus under multiple globe seeds.
- **F199** Prove early free exploration to Garden Row cannot strand later guided arrival credit. Compare arrival on foot, sled and after Continue.
- **F200** Minimize repeated west/east mission transitions when a player leaves mid-task and offscreen cleanup crosses both thresholds.

### F201–F205 · Rare signals and attention

- **F201** Replay actual event scheduling across rapid travel, pauses and reloads. Measure repeated rare invitations per active hour and clustered gaps.
- **F202** Prototype a bounded invitation cooldown that survives Continue without consuming active time while paused. Compare suppression and lost opportunities.
- **F203** Model player-selected signal expiry during pickup, event replacement and area exit. Prove a personal flag survives and selection cannot transfer to another part.
- **F204** Construct adversarial traces of simultaneous story, discovery and crew alerts. Compare deferred delivery policies for stale information and missed critical actions.
- **F205** Measure optional detour fatigue by counting interruptions per mandatory route kilometer across representative save stages and seeds.

### F206–F210 · Compass and map oracles

- **F206** Build a headless adversarial interval-packing oracle for bearings wrapping across north. Include translated names, meters and counts. Selected route wins, then nearest.
- **F207** Derive stable contact clusters as mixed robot types cross a heading seam. Measure identity churn and count conservation when bots despawn.
- **F208** Test selection precedence under alternating flag, story and rare targets at exactly coincident bearings. Generate minimal traces for stale focus after Continue.
- **F209** Compute terrain-aware direction error for target clusters across horizon and polar turns. Compare heading to actual first traversable route segment.
- **F210** Replay fast yaw and crossing contacts at multiple frame rates. Bound flicker from nearest-distance ties without suppressing an explicit selection.

### F211–F215 · Restoration continuity

- **F211** Find prop ownership disagreements between adjacent cleaned hexes, streamed distant yards and return visits. Separate permanent landmarks from removable debris.
- **F212** Compute wildlife habitat components across unloaded cells. Prevent isolated green tiles spawning herds while preserving established connected habitat.
- **F213** Quantify false completion caused by rounding near bank and district thresholds. Compare raw eligible cell IDs with reported totals after restoration.
- **F214** Replay base relocation through partially restored neighborhoods. Detect resurrected pollution and lost qualifying cells across rebuilds.
- **F215** Identify sections where water or nonworkable coast fragments prevent the final restoration reward. Supply an eligibility proof per failing seed.

### F216–F220 · Skimmer and hauler cooperation

- **F216** Prototype coastal handoff points minimizing combined water and land distance while proving every bale reachable from shore.
- **F217** Stress saturated shoreline boxes across two neighboring Skimmer routes. Detect starvation and unbounded accumulation when one hauler is recalled.
- **F218** Compare nearest-drop and batched delivery under bridge restrictions, with real travel speeds and capacity upgrades. Measure unpaid cargo tails.
- **F219** Inject stream-out at every phase of a cross-role pickup handoff. Reconcile unique cargo identities and exact cumulative income.
- **F220** Search for endless shoreline oscillation when a painted region straddles water. Recover without sending land bots across closed crossings.

### F221–F225 · Earned equipment

- **F221** Build a reachability graph for earned paints and worker skins using live availability. Detect unlock cycles requiring the item being unlocked.
- **F222** Prove per-worker appearance attribution survives duplicate display names, upgrades, selling one sibling and rebuilding the same role.
- **F223** Model a discovered optic shared between Lumi and Juno. Compare reversible assignment against permanent upgrade for stranded progression and duplicate effects.
- **F224** Generate save permutations where earned cosmetics predate stricter starter rules. Verify entitlement preservation without granting the entire catalog.
- **F225** Quantify duplicate collectible droughts after most inventory is owned. Derive a bounded discovery policy preserving rare finds.

### F226–F230 · Audio and collectibles

- **F226** Test finite track rotation under repeated scene changes with exactly three permanent tracks and one broken disc. Quantify early repeats.
- **F227** Replay damaged-disc consumption during device loss, suspension, seek and resume. Distinguish successful playback from failed starts.
- **F228** Generate multilingual discovery sequences with duplicate song titles and changing locale. Prove persistent ownership uses stable identifiers.
- **F229** Verify catalog completion remains possible after consuming every single-play recording before opening the Codex or transferring devices.
- **F230** Measure repeated audio resource retention after long autoplay, interrupted fades and base changes. Attribute growth to actual owners.

### F231–F235 · Controller and suspend resilience

- **F231** Generate synthetic input traces for focus loss during forward movement, overlays and controller reconnect. Reduce any latched action to minimum events.
- **F232** Test simultaneous keyboard and controller ownership during a manual bot release. Prove one physical intent causes one transaction.
- **F233** Replay suspend during loading and a delayed first frame. Detect real-time jumps that skip story gates or finish jobs twice.
- **F234** Compare mouse, controller and rebound action traces for equivalent command outcomes across hold and tap thresholds using production handlers.
- **F235** Stress device removal while rebinding or holding conflicting actions. Verify recoverable input state on return without resetting earned preferences.

### F236–F240 · Long-run integration

- **F236** Build a cross-version replay corpus from anonymized synthetic starter, bridge and return states. Detect semantic drift independent of serialized key order.
- **F237** Generate random valid sequences combining USB leads, painted work, manual releases and interrupted travel. Shrink the first invariant violation.
- **F238** Measure peak memory across ten Verdance reentries with mixed active events and completed construction. Separate cache warmup from retained game objects.
- **F239** Compare identical seeded 15 percent runs across different frame and simulation step sizes. Trace the first divergence in mission outcomes or spend.
- **F240** Construct a combined late-return soak with a full fleet, nearly clean districts and unfinished collectibles. Prove all remaining rewards and home routes stay reachable.
