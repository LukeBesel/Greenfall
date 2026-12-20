# Greenfall · Opus 5.5 engineering queue

Read this from origin/codex/opus-brief-6762a034. This is a new assignment, separate from the closed Fable worker instructions. Start at 6762a03497ed4ea6f291029ba11f03225b569f63 (origin/codex/night-skies-659d3015). Use Godot 4.7.2. Read AGENTS.md, docs/HANDOFF.md and docs/LUCAS_PLAN.md. This baseline predates Codex's local recovery, including the sweeper, survey changes and return pilot. Never claim a result against a feature absent on your SHA. Request a newer base through the handoff and move on.

## First shift

Use Opus 5.5. One coordinator. Start **O001** alone or assign **O001, O011, O021, O031, O041, O051** to separate Opus workers within available capacity. Run those first before filling their groups. Then prioritize O061, O071, O081, O091, O101 and O111. Take unclaimed work in order within each group. No need to finish a group before reporting a serious failure. No paid overages, model fallback, unattended scheduling or speculative infra. Keep working on independent items while capacity permits.

1. Fetch the brief and all origin/opus/*, origin/fable/* and relevant claude branches. Check prior evidence by subject as well as ID. Reuse existing tests. If equivalent work exists, record its SHA and any untested edge. Only pursue a real gap or regression. Do not repeat completed research.
2. Branch per task as opus/O001-6762a034 (substitute ID and actual base). Before coding, create docs/opus/O001.md with owner, UTC and base. Push that new branch using ordinary non-force Git only. A preexisting branch or report means skip unless explicitly released. On a collision fetch and move on. Use isolated checkouts. No shared worktree writes. If push unavailable, report local status and provide a patch without claiming remote ownership.
3. Only add docs/opus/O001.md, tests/test_opus_001.gd, tools/opus/o001/ and systems/opus/o001/ for that ID, including matching Godot UIDs. Keep headless prototypes out of startup. Put proposed production edits as unified diffs inside the report. Validate the diff in a disposable uncommitted copy when possible. Never edit live code in shared branches, change visuals, controls, map layouts, assets, localization, saves, exports, CI, Steam or build settings. No merges, force pushes, releases, messages, or PRs. Codex integrates and reviews.
4. Use isolated temporary XDG_DATA_HOME, XDG_CACHE_HOME and XDG_CONFIG_HOME per worker. Never touch real profiles. Import in a disposable checkout if needed. Run godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_opus_001.gd -gexit and neighboring suites. Check errors and assertion counts. Save exact seed, commands, platform, SHA, failure trace, expected and actual outcomes. Test real production calls, minimize each counterexample and prove a fix with the same seed. For simulations provide comparison traces against the game. Distinguish fixtures, earned scripted play and human evidence. Do not mark an unrun case green.
5. For timing use identical seeds, settings and hardware. Report sample sizes and median and tail latency. For accounting use independent ledgers and exact before/after deltas. A clean investigation needs executable coverage, a bounded search and explicit blind spots. Never commit binary saves, tokens, caches or raw giant logs.

## Hourly exchange

While active, fetch at start, roughly every 60 minutes, before switching tasks and before stopping. Each worker updates only its own report on its own branch. The coordinator alone owns opus/status-6762a034 based on the same base, file docs/opus/STATUS.md. Create it at the first claim. Append a UTC batch with one row per changed ID. Push the status branch after verified milestones and hourly while working. Include an immediate row for a blocker that could corrupt saves or block completion. Leave a final checkpoint before stopping. Do not stay running just to wait. A missed heartbeat does not release a claim.

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| YYYY-MM-DD HH:MM | O001 | claimed / reproduced / ready / bounded-pass / blocked / released | ... | ... | ... | ... | ... |

Read Codex replies with git fetch origin codex/opus-brief-6762a034 followed by git show FETCH_HEAD:docs/OPUS_REPLY.md. Record the last reply SHA read. Codex reads git fetch origin opus/status-6762a034 then git show FETCH_HEAD:docs/opus/STATUS.md and reviews the named commits. Codex alone writes docs/OPUS_REPLY.md on the brief branch. No automatic cross-chat channel exists. Use the latest explicit ID decision. Silence leaves scope unchanged. If access fails provide the same table in chat.

## Product invariants

Lumi and the dedicated Parts finder discover Parts inside junk. No digging, detectors or ordinary crew Part drops. Lift I clears all junk within 80 m of the start pad. One paid overflow per Bay. Short away trips accumulate with trade bonuses. Robots leave paints for Lumi. Swimmers serve their own shores. A pinned waypoint wins. A broken bridge redirects blocked routes. Beetle rewards belong to kills. Random music uses unlocked tracks only. Use the actual per-planet exit gates. Verdance opens early, later thresholds may climb toward 50%. Test proposed pacing separately. Keep manual play viable. Endgame tools should make returns worthwhile. Cosmetic rewards must never be required for progression.

## O001–010 · Campaign reachability
- O001 Build an executable search over all five departure, research, rocket and wallet gates. Replay the shortest softlock or a full legal witness against production predicates.
- O002 Enumerate legal early purchases that exhaust planet-local currency before the first renewable income. Find the cheapest recovery.
- O003 Compare every objective verb to a reachable interaction from its immediately preceding checkpoint with no developer inventory.
- O004 Attempt departure exactly one hex below, at and above each threshold. Compare card, rocket, map and persistent unlock.
- O005 Try returning immediately after each first landing before pad repair. Verify every route back to the unfinished world.
- O006 Delay every optional hub until after departure. Detect required resources stranded behind optional repairs.
- O007 Replay out-of-order hub repairs and pre-earned story steps. Find empty cards, repeated costs or oscillating destinations.
- O008 Start a return with no fast travel, no vehicle and an empty local wallet. Prove a walkable recovery path or report the first broken transition.
- O009 Deliver final requirements in all feasible orders, interrupt the ending and reload. Verify replay and postgame cleanup.
- O010 Trace a full five-world completion ledger including optional leftovers. Separate reachable ending from exact 100% clearance.

## O011–020 · Crash consistency and migrations
- O011 Fault inject every write boundary of a planet transfer. Recover from profile, source and destination generations without duplicate cargo, missing currency or lost crews.
- O012 Truncate and corrupt each save component independently and in pairs. Check valid backup precedence and visible recovery.
- O013 Race autosave with a pending press, carried bale and incinerator payout. Compare item identities after Continue.
- O014 Replay older planet counts after changed land masks. Ensure new cleanable cells remain reachable and earned unlocks survive.
- O015 Load profiles with missing, unknown or reordered upgrade keys. Compare prices, equipped tools and saved bonuses over two migrations.
- O016 Cross a planet boundary with a robot building, ready and just released. Verify exactly one charge and one worker.
- O017 Interrupt a paid Bay purchase at crew cap. Distinguish reserved slots from free employment after reload.
- O018 Alternate three isolated profiles across the same running process. Detect leaked world, companion, song or achievement state.
- O019 Replay writes under an injected low-space or permission failure in a sandbox. Preserve the last good generation.
- O020 Compare semantic save snapshots after 100 repeated load and save cycles including large currencies, fractional carry and IDs.

## O021–030 · Economy and pacing
- O021 Reconcile active and away crew earnings across 60 short trips versus one long trip, including multiplier changes and fractional remainders.
- O022 Compare first-hour progression for a novice, an idle player and an optimizer. Measure longest interval with no useful affordable action.
- O023 Test three departure curves against actual land counts, crew throughput and first return tools. Report time per world and grind spikes.
- O024 Search for buy, refund, trade and planet exchange cycles that generate unearned value after rounding.
- O025 Sweep Parts demand against Lumi-only and finder-assisted play. Quantify first Bay, scanner replacement and next-tool delays.
- O026 Measure upgrades by minutes saved over two return trips. Identify dominated purchases and runaway compounding.
- O027 Stress Haul Bug capacity, queue starvation and idle time across crew ratios and sparse late maps.
- O028 Compare minimum recovery income after spending every currency on allowed nonessential upgrades at each launch gate.
- O029 Audit one-time gifts, late arrival kits and restart bonuses over repeated interplanet loops.
- O030 Simulate escalating completion rewards with and without stacking. Measure travel time and economic impact separately.

## O031–040 · Last hex and geography
- O031 Enumerate every counted cell on every world. Reconcile HUD denominator, save counters, biome eligibility and an actual cleanup method for each class.
- O032 Search pentagons and face seams for asymmetric adjacency, invalid routes and stranded debris.
- O033 Place cleanup targets at planet poles and opposite the player. Bound steering failures and reproduce worst routes.
- O034 Compare accessibility before and after every base footprint changes. Detect buried pieces that still count.
- O035 Trace final water-only progress with no local Skimmer. Determine how a player can find and fund the missing tool.
- O036 Verify all 80 m starter pieces across seeds and heavy junk combinations with Lift I using real pickup restrictions.
- O037 Test a single remaining dirty cell outside signal. Verify a legal way to locate it without revealing the whole globe.
- O038 Reconcile remaining land and water after crew, player and unloaded simulation finish neighboring cells on the same tick.
- O039 Search administrative section boundaries for duplicate or unassigned cells. Compare active goal set and actual count.
- O040 Stress a fully clean world across streaming, return flight and reload. Identify any resurrected junk or lost completion.

## O041–050 · Crew scheduling and pathfinding
- O041 Randomize overlapping, disjoint and touching work orders. Prove one completion per connected patch and continued local cleanup with bounded starvation of later explicit orders.
- O042 Introduce a new building during an active path. Verify safe replanning for loaded haulers and unloaded crews.
- O043 With a broken bridge, simulate goal changes on both banks. Detect illegal crossings or a permanent idle loop after repair.
- O044 Compare city-outward selection against wandering in early play. Measure far assignments while viable near work exists.
- O045 Assign multiple coastal bases and bays. Check Skimmer home ownership, closest reachable water and valid shoreline dropoffs.
- O046 Force two cleaners and one player to claim the final item simultaneously. Verify consistent ownership and accounting.
- O047 Despawn the nearest requested robot while routing. Ensure cancellation or reassignment respects the requested count.
- O048 Vary a goal mid-haul, mid-charge and mid-repair. Detect dropped cargo, starved goals and interrupted reservations.
- O049 Explore stuck-in-mud rescue as a bounded simulation. Test unreachable distress, repeated incidents and recovery without mandatory chores.
- O050 Reconcile fleet assignments before and after unloading a town for an hour. Compare actual work and travel rather than counts alone.

## O051–060 · Runtime and memory
- O051 Attribute the worst five cold-load stalls per planet to actual work, including background joins. Prototype bounded chunking and compare time to first controllable frame.
- O052 Separate mesh generation, collision and town path costs across fresh and cached worlds. Verify cache invalidation against changed seeds.
- O053 Run repeated flights and track retained nodes, resources and memory after each settled landing. Isolate the smallest leaking sequence.
- O054 Scale from one crew to maximum workforce. Profile target searches, invalidations and frame spikes during simultaneous block completion.
- O055 Quantify autosave pause on a nearly complete planet. Prototype incremental snapshotting and prove consistency under concurrent payments.
- O056 Benchmark command-view data queries with large painted regions. Bound repeated work as signal grows without altering rendering.
- O057 Compare active versus parked simulation cost across five worlds. Detect accidental full-world scans on a single cell update.
- O058 Stress repeated menu and scene transitions for orphan timers, duplicate callbacks and stale input subscriptions.
- O059 Compare navigation under 15, 30, 60 and 120 physics samples. Isolate simulation steps that change rewards or arrival decisions.
- O060 Trace long-session precision loss and counter overflow using accelerated clocks and matched short real-time controls.

## O061–070 · Late worlds
- O061 Tidewell landing to first Dredger with no purchased extras. Prove Salt delivery, radio, Bay and release are affordable in order.
- O062 Tidewell islands after water cleanup. Detect any last cell accessible only through a locked harbor or remote base.
- O063 Trace the Tidewell exit through acquisition of the Rime chart and actual launch. Separate chart notification from launch readiness.
- O064 Rime arrival with the minimum allowed kit. Verify cold hazards, tools and paths cannot exhaust all routes to shelter.
- O065 Enumerate Rime yard repairs before and after their neighbors. Check for unavailable local materials and impossible crew requests.
- O066 Rime departure and immediate return. Reconcile local crew progress and first Anvil research costs.
- O067 Walk both Anvil quarry boarding approaches on fresh and migrated terrain. Search for unreachable interaction angles.
- O068 Compare Stillwater, Barge Cut and The Pour deliveries with a full backpack. Test conversion and interrupted repair.
- O069 Complete Anvil with each earlier planet partially clean in turn. Verify the next reachable return and final tool.
- O070 Replay a full return circuit after the final tool. Record time saved, new access and remaining compulsory flights.

## O071–080 · Guidance and novice recovery
- O071 Build a trace oracle for card, target, action prompt and available resource. Find reachable states where none of the shown actions can advance.
- O072 Break the bridge during a distant goal and approach from both banks. Check correct crossing, target restoration and competing home directions.
- O073 Simulate a novice who follows only the first visible instruction and never reads menus unprompted. Record first missing prerequisite on each planet.
- O074 Delay or dismiss all first-use messages. Verify access to replayable explanations before requiring each mechanic.
- O075 Sample every machine goal from outside and inside interaction distance. Compare actual anchor and offered interaction identifiers.
- O076 Beat the current goal while an unrelated screen is open. Check stale targets and immediate next steps on close.
- O077 Reenter with a saved custom pin beyond signal on another planet. Verify priority, clearing and world isolation without editing UI.
- O078 Reorder tutorial triggers by collecting songs, paint and keepsakes early. Prove each explanation still fires once.
- O079 Stress six simultaneous milestone events and travel. Detect permanently lost critical instructions or repeated low-priority interruptions.
- O080 Trace recoverability after a player wanders to the wrong base without funds. Bound detours, unclear prompts and required backtracking.

## O081–090 · Vehicles and collection
- O081 Establish a matched baseline of walking, actual sled and simulated sweeper workloads. Compare pieces per minute, travel and payout with no starting advantage.
- O082 Search for free power or extra pickup radius during boost, mounting, dismount and menu pause. Defer sweeper-specific proof until source is available.
- O083 Verify the post-Verdance unlock graph for Magnetizer, Auto Bale and Auto Collect, including early returns and migrated saves.
- O084 Compare magnet reach versus lift limits for mixed heavy debris. Detect a heavy piece blocking many legal pickups.
- O085 Replay held manual collection and passive collection against a simultaneous robot pickup. Preserve unique item and XP counts.
- O086 Simulate a bulk compactor with variable capacity and reload mid-cycle. Conserve mass, sale value and requested sorting credit from trash to incineration.
- O087 Measure truck upgrade breakpoints on dense streets and sparse late routes. Locate where it eclipses all other strategies.
- O088 Sweep dismount clearance around walls, water, narrow bridges and steep slopes. Check that a boxed-in vehicle can recover safely.
- O089 Test active cargo, pending airborne pieces and stack constraints during teleport, fall recovery and launch.
- O090 Test equipment and paint entitlement across worlds. Verify repeated equip cycles never stack bonuses or unlock unearned variants.

## O091–100 · Optional discoveries and rewards
- O091 Enumerate all collectible requirements across seeds and world states. Prove each has a reachable source after restoration.
- O092 Race a placed paint pickup against remote cleaning, streaming and reload. Preserve the item until Lumi claims it once.
- O093 Replay the random music selector over partial libraries and missing audio files. Measure distribution, immediate repeats and locked-song leakage.
- O094 Interrupt a one-play damaged disc at every transition. Verify consumption semantics and permanent library isolation.
- O095 Test pet feeding, discovery and Locker availability with repeated interactions, full inventories and save interruption.
- O096 Check pet, robot and Lumi bonuses for unintended permanent stacking after switching, travel and reload.
- O097 Exercise beetle pursuit across cell borders. Compare kill reward against tile completion, duplicate hits and despawn.
- O098 Verify rescue rewards and companion availability after a previously polluted location is already restored.
- O099 Reconcile achievement predicates against historical save state and replay. Use local fake platform adapters only.
- O100 Test discovery clues whose destination was collected first. Detect dead-end pins and obsolete hints after travel.

## O101–110 · Conservation and edge cases
- O101 Trace a bale through pickup, throw, bot reclaim, collection and incineration under forced stalls. Enforce exactly one payout.
- O102 Compare Perfect and ordinary compaction with mixed cargo, sorting contracts and interrupted timing windows.
- O103 Exhaust one material category after accepting a request. Prove cancellation or a remaining legal source without resetting progress.
- O104 Randomize near-simultaneous Bay releases at multiple sites. Check per-Bay exceptions and global cap recovery.
- O105 Compare actual build durations inside and outside the Bay, paused, traveling and after reload. Ensure manual release is respected.
- O106 Force a dedicated finder and ordinary crews to race for identical junk. Verify exclusive Parts ownership and no unintended clearing.
- O107 Compare event scheduling with retired detector content in legacy profiles. Detect ghost goals and impossible achievements.
- O108 Exercise the same hub's active and away income boundary at fractional timestamps. Reconcile all sources independently.
- O109 Use abnormal but valid high balances to test price scaling, display rounding versus affordability and exact subtraction.
- O110 Probe clock rollback, daylight transitions and long absences with an injected time source. Bound duplicate or negative payment.

## O111–120 · Release resilience
- O111 Build deterministic action replay and minimize the first divergence between seeded repeated runs. Capture the first object and field that disagree.
- O112 Check resource imports, case mismatches and dynamic asset paths using Linux case sensitivity and simulated case folding. Exercise the affected loaders.
- O113 Emulate unavailable optional platform services during initialization, unlock and shutdown. Confirm local progress survives without network.
- O114 Reproduce concurrent divergent profile histories in temporary directories. Demonstrate safe conflict resolution without contacting cloud services.
- O115 Exercise Unicode, combining characters, punctuation and long player names through saves, story substitutions and Continue.
- O116 Audit runtime translation substitutions for missing format arguments, plural forms and unsafe strings across all locales using actual formatter calls.
- O117 Test focus loss and device switching during paid confirmations. Confirm one action cannot execute twice.
- O118 Force resource load failures for optional media. Verify progression and replay recover without an infinite wait.
- O119 Stress quit during every transitional screen, then Continue. Classify the earliest resumable state and any lost purchases.
- O120 Construct a small release regression suite from the confirmed counterexamples. Measure runtime, repeatability and ability to catch reintroduced defects. Provide commands only, no CI edits.
