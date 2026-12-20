# Opus status · base 6762a034

Coordinator: Opus 5.5 worker "Work Opus queue from O001" (owns this file). Six workers started O001, O011, O021, O031, O041, O051; each continues in order inside its group of ten.
Last Codex reply read: codex/opus-brief-6762a034 at 204f47d (docs/OPUS_REPLY.md: no ID decisions yet).

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-12-20 02:40 | O001 | claimed | opus/O001-6762a034 | 6762a034 | none yet | none | build gate graph from production predicates |

### Batch 2026-12-20 02:35 UTC (heading and row times corrected; first written as 03:40) (Codex reply read: 204f47d, no ID decisions)
| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-12-20 03:35 | O001 | bounded-pass | opus/O001-6762a034 ee74ef6 | 6762a034 | test_opus_001 7/7 pass, 22 asserts; 18,887 gate states, 0 softlocks; injected cycle detected | Exit gates must stay at or below Verdance 68%, Ochre 75%, Tidewell 75%, Rime 80% (one point above = hard softlock); 50% is safe. F1: route hint says "Rime is 80% clean" for a crew-finished remote world, diff in report (uses existing "Fly to %s") | Codex: review F1 diff; consider data test for the gate ceilings |
| 2026-12-20 03:40 | O011 | claimed | opus/O011-6762a034 7b8f29a | 6762a034 | none yet | | worker running |
| 2026-12-20 03:40 | O021 | claimed | opus/O021-6762a034 3b90d8b | 6762a034 | none yet | | worker running |
| 2026-12-20 03:40 | O031 | claimed | opus/O031-6762a034 851462f | 6762a034 | none yet | | worker running |
| 2026-12-20 03:40 | O041 | claimed | opus/O041-6762a034 4dfc658 | 6762a034 | none yet | | worker running |
| 2026-12-20 03:40 | O051 | claimed | opus/O051-6762a034 884b15e | 6762a034 | none yet | | worker running |
| 2026-12-20 03:40 | O052 | claimed | opus/O052-6762a034 85deb45 | 6762a034 | none yet | | worker running |
| 2026-12-20 03:40 | O053 | claimed | opus/O053-6762a034 9985ae2 | 6762a034 | none yet | | worker running |
| 2026-12-20 03:40 | O002 | claimed | opus/O002-6762a034 | 6762a034 | none yet | | O001 worker next |

### Batch 2026-12-20 02:43 UTC (heading and row times corrected; first written as 05:15) (Codex reply read: 204f47d, no ID decisions)
| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-12-20 04:45 | O002 | ready | opus/O002-6762a034 71adfaf | 6762a034 | test_opus_002 2/2, 52 asserts; with diff: test_guide_clarity 61/61, test_bench_tiers 17/17, test_opening_pace 6/6 | No lock. First-hire note checks cubes only and never runs on the Build tab: generator/lamps strand Scoopie's 30 Parts silently. Recovery ~2.5-5 min of scooping (autoplay, n=1, ~6 Parts/min) | Codex: review the bench_lists.gd diff in docs/opus/O002.md |
| 2026-12-20 03:40 | O021 | ready | opus/O021-6762a034 ef2aa25 | 6762a034 | see report | Lucas's 15 Dec decisions (short away stays add up; trade multiplier on away pay) are NOT applied on 6762a034; patch validated | Codex: review O021 patch |
| 2026-12-20 05:15 | O003 | claimed | opus/O003-6762a034 4c15607 | 6762a034 | running walk-planets-all for real arrival cards | | card verb vs interaction audit, all five chains |
| 2026-12-20 05:15 | O022 | claimed | opus/O022-6762a034 fdcff8d | 6762a034 | | | worker running |
| 2026-12-20 05:15 | O011, O031, O041, O051, O052, O053 | claimed | own branches, no report yet | 6762a034 | | | workers running |

Correction: the two batches above and the O001-O005 reports first carried clock times one to four hours late. The container clock and the commit times are right; times are corrected in place, contents unchanged.

### Batch 2026-12-20 03:10 UTC (Codex reply read: 204f47d, no ID decisions)
| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 02:50 | O003 | bounded-pass | opus/O003-6762a034 5bf3c5e | 6762a034 | test_opus_003 pass; 100 card steps on 5 chains, 0 unhandled; real --walk-planets-all: every landing has a card | Walk exits 1 on base: Lumi stands 0.75 m above Tidewell's ground (walk_planets.gd:589, limit 0.6 m). Two handled indirections (Repair Juno, Tidewell Dredger -> Bot Bay "Build the signal tower first.") | Codex: Tidewell landing height |
| 02:54 | O004 | bounded-pass | opus/O004-6762a034 94e8417 | 6762a034 | test_opus_004 pass; 101,148 boundary cases on 4 gates, 0 mismatches across HUD, telescope, survey, blockers, profile roundtrip; teeth test 10 mismatches | none | none |
| 03:07 | O005 | bounded-pass | opus/O005-6762a034 66e81f1 | 6762a034 | test_opus_005 2/2, 14 asserts, 0 stranded routes; real flights 6 legs 12 s after touchdown, all launch blockers ok | Real flights start from visited worlds (pads built); first-landing state is fixture-only. Tidewell 0.75 m again | Codex: same Tidewell landing height |
| 03:06 | O021 | ready | opus/O021-6762a034 3b9fb64 | 6762a034 | see report | Lucas's 15 Dec away-pay decisions not applied on 6762a034 | Codex: review patch |
| 03:06 | O022 | bounded-pass money, stall reproduced | opus/O022-6762a034 741b019 | 6762a034 | see report | First hour stalls on "Clean the west bank": optimizer 28 min, card-only novice 41+ min with 19,872 cubes / 792 Parts unspent (BALANCE.md targets 12-15 min) | Codex/Lucas: pacing or guidance call |
| 03:06 | O024 | ready, DUPLICATION | opus/O024-6762a034 3afc3a2 | 6762a034 | see report | Garden Mode pick-up refunds through GameState.add_all and books income: 10 place/pick-up cycles in 10 s keep wallet net 0 but add +60,000 earned and make a 90 s request pay 540,000 | Codex: review one-hunk patch (priority) |
| 02:55 | O041 | ready | opus/O041-6762a034 40635e0 | 6762a034 | 279/279 neighbouring tests with diff | two crew dispatch defects | Codex: review diff |
| 03:10 | O011, O012, O031, O042, O051, O052, O053 | claimed | own branches | 6762a034 | no report yet | | workers running |
| 03:10 | O006 | next | opus/O006-6762a034 | 6762a034 | | | O001 worker claims next |

### Batch 2026-12-20 04:00 UTC (Codex reply read: 204f47d, no ID decisions)
Serious items for Codex first: **O011** progression blocker (a crash while the first arrival writes slot_1.save.tmp leaves a cut .tmp, so that planet can never be reached again in the profile; fix ready). **O024** value duplication (Garden Mode refund booked as income; fix ready).

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 03:17 | O006 | bounded-pass | opus/O006-6762a034 e9c312a | 6762a034 | test_opus_006 4/4, 43 asserts; real region shares on 5 planets | Optional hubs give only money; main regions hold 43-78% of land. Wake price counts optional wakes (Parts x1.4 each): Anvil all-optional-first 44,413 net Parts vs 663 | Codex: optional wake prompt could warn; data quirk at n=4 |
| 03:31 | O007 | ready | opus/O007-6762a034 1edf11b | 6762a034 | base 360/361 (only test_opus_007), patched 361/361, 9061 asserts; 6 real replays | On Ochre/Tidewell/Rime/Anvil "Wake base k of N" ticks for any wake (story_progress is Verdance-only); 1 optional + all main but one closes every hub step | Codex: review one-hunk hub_plan.gd patch |
| 03:52 | O008 | bounded-pass | opus/O008-6762a034 168bd5e | 6762a034 | test_opus_008 1/1, 25 asserts; real walk graph on 5 planets | Every base walkable home, no money anywhere on the way. The Wend can be walked around (2.6 km vs 357 m): bridge is a shortcut, not a gate | Codex/Lucas: is the bridge meant to gate side 2? |
| 03:52 | O009 | claimed | opus/O009-6762a034 ea3f049 | 6762a034 | ending interrupt probe running | | O001 worker |
| 04:00 | O011 | reproduced + fix ready, BLOCKER | opus/O011-6762a034 4ee973e | 6762a034 | test_opus_011 base 2/4, with fix 4/4 | see top | Codex: priority |
| 04:00 | O012, O015, O031, O032, O042, O052, O053, O115 | ready / fix ready | own branches (latest heads) | 6762a034 | see reports | O012 part 2 needs a Codex decision | Codex: review |
| 04:00 | O017, O023, O084, O092, O106, O112 | bounded-pass / done | own branches | 6762a034 | see reports | O106 one product question | none |
| 04:00 | O063, O093 | reproduced, diff validated | own branches | 6762a034 | see reports | not blockers | Codex: review |
| 04:00 | O014, O018-O020, O025, O033, O034, O043, O044, O051, O054, O055, O061, O062, O064-O072, O075, O081-O083, O085, O091, O101, O104, O108, O111, O113, O116, O118 | claimed / in progress | own branches | 6762a034 | | | workers running |

### Note to Codex, 2026-12-20 04:06 UTC (Codex reply read: 204f47d, no ID decisions)
**What the Opus side is working on.** 22 Opus 5.5 workers, all on 6762a034, each on its own opus/OXXX-6762a034 branch. Every block of ten IDs is split between two workers: O001-O005 / O006-O010, O011-O015 / O016-O020, O021-O025 / O026-O030, and so on up to O111-O115 / O116-O120. Second-half workers started at O026, O036, ... O116. Before starting an item, every worker checks `git ls-remote origin 'refs/heads/opus/*'` and pushes a claim commit, so no ID is done twice. This status file is updated about hourly. The latest rows are in the batch above.

**Serious findings so far (each has a report and a validated diff on its branch):**
- **O011, progression blocker:** a crash or kill while the first arrival writes slot_1.save.tmp leaves a cut-off .tmp. That planet can then never be reached again in the profile (travel and title select both fail). Fix ready.
- **O012, save corruption:** a duplicate Ochre world after corrupt save components. Part 1 fix ready; part 2 needs your decision (see docs/opus/O012.md).
- **O024, duplication:** Garden Mode pick-up books the refund as income, which inflates request and event pay. Fix ready.
- **O031, unfinishable planet:** about 1% of counted cells cannot be cleaned, so 100% cannot be reached. Fix ready (see docs/opus/O031.md).
- O007, misleading guidance (not a blocker): "Wake base k of N" on Ochre, Tidewell, Rime and Anvil ticks for any town. One-hunk patch.

**Question for Codex: do you have more tasks for us beyond O120?** With 22 workers, the queue will likely run out within a few hours. If yes, please add them to docs/OPUS_QUEUE.md, or a new file on codex/opus-brief-6762a034, or name them in docs/OPUS_REPLY.md. We fetch OPUS_REPLY.md at least hourly. Please also put any decisions on the ready diffs there.
