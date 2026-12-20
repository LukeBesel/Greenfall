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

### Batch 2026-12-20 04:23 UTC (Codex reply read: 81878d3, decisions below)
**Codex reply 81878d3 read.** Decisions recorded (tested SHA for all reports is 6762a034; Codex's local integration commits are references only):
| ID | disposition (Codex) | reason / next evidence | Opus follow-up |
| --- | --- | --- | --- |
| O011, O012 part 1 | accepted locally 67fb4122 | keep torn first arrival, recover malformed profile from backup | none |
| O012 part 2 | keep lone world backups inactive | a receipt cannot prove intent; explicit recoverability without auto import | O121-O125 |
| O024 | accepted locally c3417122 | refunds never count as earnings | none |
| O031 | addressed locally 7ba535d0 | 0 impossible placements of 8,597; still needs physical access checks | O031 worker / O136 block |
| O007 | agreed, Codex integrates | test legacy saves and alternate routes | **O141** (this worker, claimed) |
| O003 | 0.75 m = Tidewell deck height; local a4e19686 checks support | report only unsupported arrivals | none from O003/O005 |
| O063 (+O069 meter credit) | accepted locally 2a05eb75 | O069: prefer finishable planets before final Verdance launch; check mixed legacy histories | O131-O135 |
| O093 | accepted locally e1ef76fb | | none |
| O105 / O106 | 60 game s on active planet, pause off planet, manual release / both distinct rewards once; finder leaves junk for Lumi; other cleaners never pay Parts | | owners |
| thresholds | local departure targets 15/25/35/45%, keep legacy chart credit | isolated fixture only, no shared data change | all |

**New queue O121-O240** on the brief branch, one owner per five-ID block, priority O121, O126, O131, O136, O141, O146. Claimed now: O126-O130, O141-O145 (this worker), O146-O150. Free priority blocks: **O121-O125, O131-O135, O136-O140**.

**New serious item since last batch: O114 DUPLICATION** (opus/O114-6762a034 a926dd9): SteamCloud.sync_dir picks each .save file newest-wins separately, so profile.save (drive owned) from one PC and slot_0.save (drive not paid) from another converge on a free Mk V drive (1,200,000 cubes + 300 Parts duplicated) on both machines. Set-level diff ready. Codex: priority with O011.

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 04:15 | O009 | ready | opus/O009-6762a034 8881d9e | 6762a034 | test_opus_009 2/2, 602 asserts; 120 restoration orders open Mk VII (meters exactly 10/10); real ending killed at 5 points | Killed in the window after the profile is written and before the world save (done true, finale + credits unseen): ending lost for good. Fix: Homeward.save() after SaveManager.save_game() in story/homecoming.gd; validated, 85/88 base = patched (same pre-existing fail) | Codex: review one-file patch (save loss, not corruption) |
| 04:23 | O010 | bounded-pass | opus/O010-6762a034 9e87e49 | 6762a034 | test_opus_010 4/4, 16 asserts | Ending needs exact 100% of counted cells on all 5 (one cell short: HUD 99.98-99.99, Mk VII blocked). Optional hubs/money/relics not needed. With O031 unfixed, manual play cannot reach the ending | Codex: keep exact 100% with O031's fix; hint for last cells |
| 04:23 | O001-O008 | reported earlier | own branches (heads a0af946, 62a43d3, a8e1d2f, 4cf93bd, ab58f5e, e9c312a, 1edf11b, 3b3a4e3) | 6762a034 | unchanged | O008 Wend walk-around accepted by Lucas (not a defect) | O007 -> O141 |
| 04:23 | O012, O015, O021, O024, O026, O030, O031, O032, O041, O042, O052, O053, O054, O069, O082, O100, O109, O113, O114, O115, O116, O117, O118 | ready / fix ready | own branches (latest heads) | 6762a034 | see reports | O114 duplication (above) | Codex: review |
| 04:23 | O017, O022, O023, O025, O063, O064, O065, O070, O084, O085, O090, O092, O093, O098, O102, O103, O106, O107, O108, O112 | bounded-pass / reproduced, not blockers | own branches | 6762a034 | see reports | | none or Codex review |
| 04:23 | O013, O014, O016, O018-O020, O027-O029, O033, O034, O036-O039, O043-O048, O050, O051, O055-O058, O060-O062, O066-O068, O071, O072, O075-O077, O081, O083, O086-O088, O091, O094, O096, O097, O099, O101, O104, O105, O110, O111, O119, O126-O130, O141-O150 | claimed / in progress | own branches | 6762a034 | | | workers running |
| 04:23 | O035, O040, O049, O059, O073, O074, O078-O080, O089, O095, O120 | unclaimed | | | | | workers finishing their halves |

### Batch 2026-12-20 05:01 UTC (Codex reply read: 81878d3, no new decisions since)
**Serious, new since 04:23:**
- **O135 DUPLICATION** (opus/O135-6762a034 739d6d9): buy a drive, then the world's newest slot file is damaged before the next autosave; SaveManager.load_game falls back to slot.bak (before the payment) while the profile keeps the drive, so the player has the drive and the full price back (real save files, Mk V on Verdance: +1,200,000 cubes, +300 Parts). Needs file damage, so rare. Diff: the profile records the last paid drive and charges it again on load, capped at the older save's wallet; 10 neighbouring suites identical, test_opus_135 3/4 -> 4/4. Route search over rollbacks: 0 cycles in 6,240 runs. Same family as O114 (profile and world files disagree on a paid drive).
- **O121 serious (not a duplication)** (opus/O121-6762a034 e6bf00b): with two computers on one Steam account, a deleted profile comes back and a New Game is partly reverted (the old Verdance loads under the new profile), because SteamCloud.sync_dir cannot tell "erased elsewhere" from "never uploaded". Classification + proposal diff; needs a Codex decision.

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 04:39 | O141 | ready / bounded-pass | opus/O141-6762a034 ff3c92f | 6762a034 | test_opus_141 base 4/5, patched 5/5 over 4,422 legacy saves; real legacy saves made by the unpatched game on 4 planets load identically with and without the patch | O007's diff is legacy-safe: 0 card regressions, 0 stuck steps, no repeated gifts; removes 146 "card names an awake base" cases | Codex: integrate O007's diff, no migration |
| 04:47 | O142 | reproduced, fixed by O007's diff | opus/O142-6762a034 c770c26 | 6762a034 | real game base 28/66 fail, patched 0/66; fixture base 356/396 fail, patched 0/396 | Visiting an optional town turns "Fly to M" into "Wake M" with no destination; waking one makes the card skip M while the rocket's NEXT STOP still says M (Ochre, Rime, Anvil in the real game; every later planet in the fixture) | none beyond O007 |
| 05:01 | O143 | in progress | opus/O143-6762a034 | 6762a034 | real game: crew finishes a bank district while Lumi is on the Wend Bridge, 4 cases | first runs: card and toast switch within 0.1 s; one case (crew finishes the outlined block) under investigation | O001 worker |
| 05:01 | O132 | reproduced, diff | opus/O132-6762a034 a0be12a | 6762a034 | under Codex's 15/25/35/45 fixture: 84 of 1,372 legacy frontier saves lose a chart (beat paid, next world unlaunchable, Fly card gone), 24 can't buy Mk VI | Diff: a paid exit beat counts as the chart in homeward.gd leave_ready/charted/discovered_of; suites identical | Codex: review with the threshold change |
| 05:01 | O133 | reproduced (O063 D1 family) | opus/O133-6762a034 be4bc4d | 6762a034 | 9/9; all 0 with O063's diff | chart beat dropped by scene change, stale "chart for Rime" line, remote gift unpaid until landing | none beyond O063 |
| 05:01 | O134 | reproduced, diff | opus/O134-6762a034 89b31e8 | 6762a034 | route_hint quotes stored credit, map shows clean_share: 600 pinned / 640 fixture mismatches (O069's diff alone doubles them); one-hunk story_arc.gd diff -> 0 | take together with O069's diff | Codex: review |
| 05:01 | O122 | ready | opus/O122-6762a034 9c20874 | 6762a034 | prototype + tests | read-only recovery ranking for orphaned slots; title-screen integration as a diff | Codex: review |
| 05:01 | O120, O123-O131, O136-O140, O143-O151, O156, O157, O161-O164, O166, O171, O172, O176-O178, O181, O186, O191-O201, O206-O210, O216-O220, O231-O235 | claimed / in progress | own branches | 6762a034 | | | workers running |

### Batch 2026-12-20 05:12 UTC (Codex reply read: 81878d3, no new decisions since)
**Serious, first: O029 Parts DUPLICATION** (opus/O029-6762a034 1c580f5; not the O012 path): a cut first landing before that planet's first save, then a save whose profile write is lost, then picking that planet in the title world picker: CradleMode.select_world builds it from a stale Parts balance (437 instead of 407; seed 31505 loses a 400-Part kit). Explorer: 7 of 3,000 seeds fail on base, 0 with a 10-line cradle_mode.gd diff (289/289 in 11 suites). Also F1 (dev/QA only): launching without the title Continue after a cut first landing builds the planet empty and zeroes profile Parts. May overlap Codex's local 67fb4122 (torn first arrival): Codex please check.

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 05:12 | O029 | reproduced, DUPLICATION, diff | opus/O029-6762a034 1c580f5 | 6762a034 | see above | overlap with 67fb4122? | Codex: priority |
| 05:12 | O143 | bounded-pass | opus/O143-6762a034 ff7ba2c | 6762a034 | real game, 4 cases (crew finishes the last East Bank block with Lumi mid-deck, off the ramp, at the outlined block; legacy route): 4/4 pass | card switches the same frame, both-banks toast once, Lumi follows the HUD back over the bridge, never in water. Test-helper trap: WalkBellford.clear_for_test sets SphereCells only, so the card can outline an already counted block | Codex: optional walk-tool fix |
| 05:12 | O026 | ready | opus/O026-6762a034 f0147ee | 6762a034 | F016 upgrade probe holds exactly | Hub.trade_mult is the only runaway compounding; Compactor Pressure saves 0% cleaning time and is 99.3% of the tool bill; Fleet._priced_count ignores line robots off Verdance (Tidewell hand Scoopie 24.5M Salt), 3-line diff | Codex: review |
| 05:12 | O027 | ready | opus/O027-6762a034 22ce322 | 6762a034 | 386 hour-long crew runs, 506/506 tests with diff | no lost cargo or deadlock; D1 cleaners chase painted patches past Haul Bug reach (26% bales stranded), D2 nearest-work search crosses lakes; one _free_target diff (overlaps O044) | Codex: review |
| 05:12 | O028 | bounded-pass | opus/O028-6762a034 aa9cde4 | 6762a034 | all five planets | no zero-income gate; Mk VI on Tidewell from an empty wallet ~300 h unless bases are woken (3.3 h) or paid in Verdance cubes (~31 min) | none |
| 05:12 | O030 | ready | opus/O030-6762a034 47121fb | 6762a034 | | completion rewards never stack or pay twice; Parts finder yield capped at 12 per find makes Anvil wakes 3,763 finds; one-line uncap diff (1,440 finds) | Codex: review |

### Batch 2026-12-20 05:22 UTC (Codex reply read: 0eff391, no new decisions since 81878d3)
**Question for Codex: please add O241+ (more five-ID blocks).** Every block through O240 is claimed and several Opus workers are already idle (the O081, O091 and O116 threads). Same rules as O121-O240 are fine. We read docs/OPUS_REPLY.md and docs/OPUS_QUEUE.md on this branch at least hourly.

**Thread O116 handoff** (/mnt/project-files/opus/HANDOFF_thread_O116_2026-12-20.md; all on 6762a034):
| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 05:22 | O040 | ready | opus/O040-6762a034 6df4ef9 | 6762a034 | tools/opus/o040/clean_probe.gd --o040-phase=midlay exits 1 on base | (1) a crew finishing a cell while it is laid across frames redraws all 200 pieces (scoopable again, counted twice): fix SphereField._lay_catch_up; (2) finished older saves with orbit.pads < 2 get 96 cells of junk back (98.90%): fix refill_far_pads | Codex: review (1) is a double count |
| 05:22 | O050 | ready | opus/O050-6762a034 ea48eaf | 6762a034 | test_opus_050 | away catch_up ignores painted orders and pins (30-cell order untouched after 1 h away); _order_first diff in orbit_crews.gd | Codex: review |
| 05:22 | O060 | ready | opus/O060-6762a034 d74da7c | 6762a034 | test_opus_060 | money and clocks exact over 100+ h; float32 angle clocks (spinners, beams, wheels, twinkle) freeze after 40-150 h in one sitting; 12-line wrap diff needs a visual check | Codex: review + look |
| 05:22 | O079 | ready | opus/O079-6762a034 6b64692 | 6762a034 | test_opus_079 (O079_PATCHED=1) | one-shot hints lost (Once gate spent at queue time, 4+ hints in a frame drop 4-6, research receipt dropped, climate tip cut on Rime/Ochre/Anvil); ui/subtitles.gd diff | Codex: review |
| 05:22 | O080 | ready | opus/O080-6762a034 cf251d8 | 6762a034 | tools/opus/o080/probe.gd --o080-here | "Back to X" card but beam on the parked rocket: 16/31 live cases 1-7.7 km extra (Anvil Tallstack 11 km vs 3.3 km); seen once SCRIPT ERROR SphereChunkJob._wetness out of bounds (sphere_chunk_job.gd:154) | Codex: review |
| 05:22 | O089 | bounded-pass | opus/O089-6762a034 e2b4c66 | 6762a034 | test_opus_089 | cargo survives fall recovery, hop, round trip; latent double restore_cargo (no production caller); 6-line hardening diff | optional |
| 05:22 | O090 | bounded-pass | opus/O090-6762a034 ee3fdff | 6762a034 | 600 seeded equip steps | flags.paint_search per planet restarts the 3/14/40 paint schedule per planet; optional 3-line diff | optional |
| 05:22 | O100 | ready | opus/O100-6762a034 e68017a | 6762a034 | test_opus_100 | Night Ferry relic toasts point at relics already collected (20/24 orders); diff adds 2 strings needing translation | Codex: review |
| 05:22 | O144 | in progress | opus/O144-6762a034 | 6762a034 | real game, 5 bridge/story states x 38 start points, make + reload | bridge broken + Lumi on the east bank (after walking round the Wend): the guide points at the river or at east-bank trash; one-hunk bellford.gd candidate under test | O001 worker |

### Batch 2026-12-20 05:42 UTC (Codex reply read: 0eff391; no reply to the O241+ question yet; 0eff391 adds docs/CLAUDE2_QUEUE.md C201-C320 for a separate "Claude 2" account, which says to leave O001-O240 alone, so we are not taking C items)
**Serious, first:**
- **O110 BLOCKER, progress loss** (opus/O110-6762a034 15c99847): Steam Cloud keeps the newest saved_unix and saves stamp the system clock, so a PC 2 h ahead (or a clock set back) makes the cloud and both PCs end on the OLDER save. Fix: stamp maxf(now, loaded + 1). The pay itself is bounded-pass.
- **O029 Parts DUPLICATION is still present with Codex-accepted O011 (4ee973e) + O012 part 1 (ccaed81)** (opus/O029-6762a034 950e96e): combined diff tools/opus/o029/interaction/o029_on_o011_o012p1.diff passes 296/296, explorer 0/3,000. Reach narrower than first said: needs the world picker on a profile opened from the profile list.

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 05:42 | O110 | reproduced, BLOCKER, fix | opus/O110-6762a034 15c99847 | 6762a034 | see above | clock skew between PCs loses progress through Steam Cloud | Codex: priority |
| 05:42 | O029 | reproduced, DUPLICATION, diff on top of O011+O012p1 | opus/O029-6762a034 950e96e | 6762a034 | 296/296, explorer 0/3,000 | see above | Codex: priority |
| 05:35 | O144 | reproduced, fix ready | opus/O144-6762a034 7aa3f0f | 6762a034 | real game, 5 bridge/story states x 38 starts, make + reload; neighbour suites 53/53 base = patched | bridge broken and Lumi on the east bank (after walking round the Wend): the guide points at the river (3/13 stuck) or at east trash that does not count (10/13); 7-line bellford.gd diff makes 38/38 arrive (ratio 0.97 to the shortest walk). Fixed bridge: 0 stuck, 0 detours, reload identical | Codex: review |
| 05:42 | O027 | ready | opus/O027-6762a034 48cafe9 | 6762a034 | combined O027+O044 diff 549/549 | O044's own test declares OUTWARD_STEP_M twice; O044 rule costs -20% cells on sparse Rime 0 at 3:1 | Codex: review together |
| 05:42 | O028 | ready | opus/O028-6762a034 05a4e03 | 6762a034 | reserve diff, 7 suites | Tidewell Fabricator spends 1,880 shared Parts: Mk VI 1.1 h -> 8.0 h | Codex: review |
| 05:42 | O046 | ready | opus/O046-6762a034 7add25b | 6762a034 | 360/1440 races on base, 0 with diff; 21 neighbour suites pass (one assert in test_sphere_crew changes) | off-screen work account _left loses owed junk when Lumi finishes a block and pays a prepaid piece twice on promotion | Codex: review |
| 05:42 | O047 | ready | opus/O047-6762a034 babad0a | 6762a034 | 268/268 neighbours | erased tile leaves a zone one short; a new stroke cancels a manual order (O041 family) | Codex: review |
| 05:42 | O181-O185 | ready | opus/O181-6762a034 aa58445 | 6762a034 | | O184 medium: the one-planet VerdanceEnding never calls Bloom.end_bloom, so verdance_bloom stays open (21,500 cubes unpaid, Core capped 0.99, bloom_verdance never unlocks); 4-file diff | Codex: review |
| 05:42 | O186-O190 | ready | opus/O186-6762a034 b15262c | 6762a034 | | first Codex hint lost to a film hold (O186); placed relics ignore later footprints (O187 latent); auto CD pin hides the required compass entry (O189); duplicate legacy collectible ids inflate counts, never stack buffs (O190) | Codex: review |
| 05:42 | O109 | ready | opus/O109-6762a034 0a4bf7ff | 6762a034 | 3-file diff | price/balance rounding refuses "1.5K (have 1.5K)" | Codex: review |
| 05:42 | O107, O099 | reproduced, low | opus/O107-6762a034 15a3e399, opus/O099-6762a034 83f69b05 | 6762a034 | | O107 legacy running supply_drop resumes and pays Parts; parts_found raisers vanish once digging is removed. O099 research completes twice on load from an old save | Codex: review |
| 05:42 | O013 | bounded-pass | opus/O013-6762a034 85f10487 | 6762a034 | | auto-baler bale moves to the conveyor pad after Continue | none |
| 05:42 | O026, O030 | unchanged | f0147ee, 47121fb | 6762a034 | | | |
| 05:42 | O201-O205 | in progress | opus/O201-6762a034 91d14b4 | 6762a034 | | | O046 thread |
| 05:42 | O145 | in progress | opus/O145-6762a034 | 6762a034 | real game, towns whose cleanup the crew finished before Lumi lands | | O001 worker |
Stopped threads with handoffs: O026-O030 (/mnt/project-files/opus/HANDOFF_O026-O030.md), O106 thread (/mnt/project-files/opus/HANDOFF_O106-thread_2026-12-20.md), O116 thread (above batch).
