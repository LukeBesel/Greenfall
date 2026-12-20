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


## Batch 06:19 UTC (2026-12-20): Codex af9de09 read, consolidation for Codex, full branch index
Last OPUS_REPLY read: codex/opus-brief-6762a034 @ af9de094 ("Claude 1 follow-up after O240"). C201-C320 left to Claude 2. No schedules, no fallback.
New groups and owners (claims checked with ls-remote first): O241-O245 Verdance automatic hiring -> O041 thread; O246-O250 fleet size 16..392 -> O116 thread; O251-O255 stress 98..2000 -> O051 thread; O256-O260 return to Verdance after later tools vs never leaving -> this thread (claims pushed 06:2x).

### Consolidation Codex asked for first (every link is an opus/* branch on 6762a034; production untouched on all)

| Risk | ID | branch @ head | reproduction / regression test | integration diff |
|---|---|---|---|---|
| Clock-skew save rollback (Steam Cloud, clock set back) | O110 | opus/O110-6762a034 @ 15c99847 | tests/test_opus_110.gd | tools/opus/o110/o110.diff |
| Same family: Steam Cloud per-file newest-wins mixes two PCs (drive owned unpaid / paid unowned) | O114 | opus/O114-6762a034 @ a926dd9a | tests/test_opus_114.gd | tools/opus/o114/steam_cloud_set_rule.diff |
| Reward inflation: Garden Mode pick-up refund booked as income | O024 | opus/O024-6762a034 @ 3afc3a2c | tests/test_opus_024.gd | diff in docs/opus/O024.md (Codex accepted locally c3417122) |
| Reward inflation: goal / Bloom / egg cube rewards booked as income, inflate request and event pay | O159 | opus/O159-6762a034 @ d6937ef2 | tests/test_opus_159.gd | 3-file diff in docs/opus/O159.md |
| Duplication: Parts via title world picker (still present with O011+O012p1) | O029 | opus/O029-6762a034 @ 950e96ee | tests/test_opus_029.gd | tools/opus/o029/interaction/o029.diff (+ o011/o012p1 interaction diffs) |
| Missing final Bloom: one-planet VerdanceEnding never calls Bloom.end_bloom (21,500 cubes unpaid, Core 0.99) | O184 | opus/O181-6762a034 @ aa584450 | tests/test_opus_184.gd | 4-file diff in docs/opus/O181.md |
| Guide mismatch: "Back to X" card, beam on parked rocket (up to 11 km vs 3.3 km) | O080 | opus/O080-6762a034 @ cf251d8d | tests/test_opus_080.gd, tools/opus/o080/probe.gd | diff in docs/opus/O080.md |
| Guide mismatch: route_hint quotes stored credit, map shows clean_share | O134 | opus/O134-6762a034 @ 89b31e8c | tests/test_opus_134.gd | one-hunk story_arc.gd diff in docs/opus/O134.md (with O069 per O131) |
| Guide mismatch: card names an awake/optional town, NEXT STOP disagrees | O007/O142 | opus/O007-6762a034 @ 1edf11bf, opus/O142-6762a034 @ c770c26 | tests/test_opus_007.gd, tests/test_opus_142.gd, tests/test_opus_141.gd (legacy) | /mnt/project-files/opus/o007/o007_story_progress.patch |
| Guide mismatch: bridge broken, Lumi east of the Wend, guide points at the river | O144 | opus/O144-6762a034 @ 7a96c206 | tools/opus/o144/guide_probe.gd (real game) | /mnt/project-files/opus/o144/o144_bellford.patch |
| Guide mismatch: far last hex of a crew-cleaned town called "Too heavy. Buy Lift" | O145 | opus/O145-6762a034 @ 5e9410cb | tools/opus/o145/arrive_probe.gd (real game) | /mnt/project-files/opus/o145/o145_objectives.patch |
| Command view performance with large painted regions | O056 | opus/O056-6762a034 @ edaf0a1c | tests/test_opus_056.gd, tools/opus/o056/bench.gd | tools/opus/o056/o056.diff |

Other open serious items already flagged in earlier batches: O011 (cut slot .tmp locks planet, accepted locally), O135 drive duplication via slot.bak, O029 above.

### New rows this batch

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
|---|---|---|---|---|---|---|---|
| 06:19 | O145 | reproduced, diff | opus/O145-6762a034 5e9410cb | 6762a034 | 28 real arrivals on 5 planets, 0 FAIL, right card at 0.00 s; ONE-hex-left at the current stop: "Too heavy. Buy Lift" at +2 s for a liftable hex 327-344 m out, beam to the rocket; patched beam holds 15 s; 268 neighbour tests identical | low; patch delays the real Too-heavy line while trash_beam has a target | Codex: take the one-line diff or widen _far_hex |
| 06:19 | O051-O055 | ready (see handoff) | heads O051 adf6208, O052 0d639579, O053 5fee614, O054 6e5bd8d, O055 884a0e2 | 6762a034 | rows in /mnt/project-files/opus/HANDOFF_O051-O055_2026-12-20.md | | Codex review |
| 06:19 | O201-O205 | O203 ready, rest bounded-pass | opus/O201-6762a034 1f22ac6 | 6762a034 | O201 replay 30/60/144 Hz conserves junk; O202 240 races single ownership; O204 64 robots 5-60 fps same cells; O205 no wall-clock progression | O203: WorldEvents._paused ignores Loader.active, events and countdown run behind the loading screen (>=1.8 s a load); one-line diff | Codex: O203 diff |
| 06:19 | O131 | ready | opus/O131-6762a034 c1f0484 | 6762a034 | test_opus_131 5/5; fewest flights fresh->Mk VII = 8; card takes extra legs after Anvil in 76/81 pinned, 23/24 Codex-gate histories; O069 diff: 0 extra in 105 | | Codex: O069 diff + O134 hunk together |
| 06:19 | O196-O200 | O196/O198/O199 reproduced, O197/O200 bounded-pass | O196 ab7c37e, O197 1b0a408, O198 f99f2ea, O199 c745176, O200 e2850db | 6762a034 | O196 14/48 tip x beat cells lose a first-use tip; O198 discovery stream silences Juno cue (24 finds = 282 s); O199 event banner keeps old Interact key after remap; O200 actionable card at 0 s on every later landing | diffs in each report (wren.gd, Subtitles.guide_ready 30 s fallback, events.gd 9 lines) | Codex review |
| 06:19 | O111-O120, O156-O165 | all done; O114, O159 serious | table in /mnt/project-files/opus/HANDOFF_O111-O120_O156-O165.md | 6762a034 | O114 DUPLICATION/lost purchase via Steam Cloud per-file sync; O159 unearned cubes booked as income | see consolidation table | Codex: O114, O159 first |

### Full branch index (every opus/O* branch on origin at this batch; state = the report's State line, blank where the report puts state in a table)

| ID | branch @ head | state |
|---|---|---|
| O001 | opus/O001-6762a034 @ a0af946b | bounded-pass for progress gates, one guidance defect (F1) with a validated diff |
| O002 | opus/O002-6762a034 @ 62a43d3f | ready (no lock; one silent-stranding defect with a validated diff) |
| O003 | opus/O003-6762a034 @ a8e1d2f0 | bounded-pass (no card verb without a route), one landing check failing on base (below) |
| O004 | opus/O004-6762a034 @ 4cf93bde | bounded-pass (101,148 cases, 0 mismatches) |
| O005 | opus/O005-6762a034 @ ab58f5eb | bounded-pass (no blocker found; one non-blocking finding) |
| O006 | opus/O006-6762a034 @ e9c312a4 | bounded-pass (nothing required is stranded behind an optional hub; one cost trap and two small notes |
| O007 | opus/O007-6762a034 @ 1edf11bf | ready. One defect was reproduced in the real game and in a fixture. A one-hunk patch was validate |
| O008 | opus/O008-6762a034 @ 3b3a4e38 | bounded-pass. A walkable recovery path exists from every base and the rocket's site to home on all fi |
| O009 | opus/O009-6762a034 @ 8881d9eb | ready. Every order of final requirements opens the Homeward drive. An ending interrupted before i |
| O010 | opus/O010-6762a034 @ 9e87e494 | bounded-pass (no new defect; one coupling with O031 that matters for the ending) |
| O011 | opus/O011-6762a034 @ 4ee973e6 | reproduced + fix ready. Serious: progression blocker. |
| O012 | opus/O012-6762a034 @ ccaed81d | reproduced + fix ready (part 1), part 2 needs a Codex decision |
| O013 | opus/O013-6762a034 @ 85f10487 | bounded-pass for duplication and loss (no bale duplicated or lost, no payout made twice |
| O014 | opus/O014-6762a034 @ 2caa5988 |  |
| O015 | opus/O015-6762a034 @ 2b31854b | reproduced + fix ready (one finding), rest bounded-pass |
| O016 | opus/O016-6762a034 @ fb09a43f | bounded-pass (no defect; one optional tidy-up diff) |
| O017 | opus/O017-6762a034 @ 5c06d145 | bounded-pass (no defect found) |
| O018 | opus/O018-6762a034 @ fc78ba34 |  |
| O019 | opus/O019-6762a034 @ 5b13b60d |  |
| O020 | opus/O020-6762a034 @ 611ca0b9 |  |
| O021 | opus/O021-6762a034 @ 3b9fb64f | ready (reproduced on production calls; integration-ready patch validated in a disposable copy) |
| O022 | opus/O022-6762a034 @ 741b0196 | bounded-pass on money, reproduced stall on guidance (no production edit proposed: the fix is a pa |
| O023 | opus/O023-6762a034 @ 334f3504 | done (model only; no production change proposed) |
| O024 | opus/O024-6762a034 @ 3afc3a2c | ready: one value-duplication defect reproduced on production calls, one-hunk patch validated in a |
| O025 | opus/O025-6762a034 @ a88b9565 | done (measurement; no production change proposed) |
| O026 | opus/O026-6762a034 @ f0147eef | ready (analysis and one small validated diff). Not a progression blocker. No save corruption or d |
| O027 | opus/O027-6762a034 @ 48cafe93 | ready. Two defects were reproduced and minimized. One diff fixes both. It was |
| O028 | opus/O028-6762a034 @ 05a4e03c | bounded-pass. No state with zero renewable income was found at any gate. One extreme recovery tim |
| O029 | opus/O029-6762a034 @ 950e96ee | reproduced + fix ready (two defects, one fix of 10 lines, validated) |
| O030 | opus/O030-6762a034 @ 47121fb2 | ready. No double counting, no unbounded cross-planet stacking and no reward that can be earned tw |
| O031 | opus/O031-6762a034 @ 9d1222d9 | reproduced, fix ready (one defect; all other ledgers reconcile) |
| O032 | opus/O032-6762a034 @ da944669 | bounded-pass on topology and routes; one geometry defect, fix ready |
| O033 | opus/O033-6762a034 @ 3049c2af |  |
| O034 | opus/O034-6762a034 @ b22a52f8 |  |
| O035 | opus/O035-6762a034 @ ae9fdcfc | bounded-pass. No progression blocker, no save or duplication issue. One small guidance gap on Tid |
| O036 | opus/O036-6762a034 @ 89bab384 | ready (defect reproduced in the real game, fix diff validated in a disposable copy) |
| O037 | opus/O037-6762a034 @ 7bf3680a | ready (defect reproduced on base in the real game, fix diff validated in a disposable copy) |
| O038 | opus/O038-6762a034 @ b65cc7ec | ready (one ledger defect reproduced on 6 of 7 runs on base, fix diff validated: 0 failures on the |
| O039 | opus/O039-6762a034 @ 7ea2aaf2 | reproduced (one boundary defect with a validated diff; no duplicate or unassigned counted cell on |
| O040 | opus/O040-6762a034 @ 6df4ef9c | reproduced, fix ready (two defects, neither loses the stored completion; core round trip passes) |
| O041 | opus/O041-6762a034 @ 40635e03 | ready (two defects reproduced, minimized, fixed in a proposed diff; 279/279 neighbouring tests pa |
| O042 | opus/O042-6762a034 @ 92c2580f | ready (no lost work or cargo; one replanning defect with a validated diff; one far-record risk do |
| O043 | opus/O043-6762a034 @ c010c0b8 |  |
| O044 | opus/O044-6762a034 @ 75d3e987 |  |
| O045 | opus/O045-6762a034 @ 86ce78b0 |  |
| O046 | opus/O046-6762a034 @ 7add25b3 | ready (two small accounting defects in the off-screen work account, minimized, one fix diff; owne |
| O047 | opus/O047-6762a034 @ babad0a7 | ready (two low-severity dispatch defects, proposed diff validated) |
| O048 | opus/O048-6762a034 @ 1012e354 | bounded-pass for cargo, Parts and reservations (no loss, no duplication, no stale claim in 976 se |
| O049 | opus/O049-6762a034 @ 57be0ab0 |  |
| O050 | opus/O050-6762a034 @ ea48eaf3 | ready. Reproduced on production calls. The diff below was validated in a disposable worktree of t |
| O051 | opus/O051-6762a034 @ adf62081 | ready (bounded-pass on headless; Mac/GPU timing not measured) |
| O052 | opus/O052-6762a034 @ 0d639579 | ready (measurements + cache-key audit done; two proposed diffs validated in a disposable copy) |
| O053 | opus/O053-6762a034 @ 5fee6148 | ready (three retention leaks reproduced and fixed by a validated diff; one bounded growth with an opt |
| O054 | opus/O054-6762a034 @ 6e5bd8d4 | ready (bounded-pass for crew searches; one real spike, already known as F093, reconfirmed and re- |
| O055 | opus/O055-6762a034 @ 884a0e21 |  |
| O056 | opus/O056-6762a034 @ edaf0a1c | ready (diff below; production code untouched on this branch) |
| O057 | opus/O057-6762a034 @ b78c1a93 | ready (two small diffs below, validated in a disposable copy). No save corruption, no progression |
| O058 | opus/O058-6762a034 @ 9cfdebd9 | bounded-pass (no orphan nodes, timers, tweens, duplicate callbacks, double saves or stale input h |
| O059 | opus/O059-6762a034 @ 5db5e897 | ready (one rate-dependent arrival decision reproduced, minimized and fixed in a proposed diff tha |
| O060 | opus/O060-6762a034 @ d74da7c1 | ready (game-logic accumulators: bounded-pass; float32 visual clocks: reproduced, diff validated i |
| O061 | opus/O061-6762a034 @ 9bd91ddb | reproduced (affordability: bounded-pass; one card-stall defect F1 with a validated diff) |
| O062 | opus/O062-6762a034 @ d7a391ad | reproduced (no progression blocker: every counted cell is reachable by Lumi; 146 |
| O063 | opus/O063-6762a034 @ 97ec2811 | reproduced (D1, narrative/meter ordering, not a blocker) with a validated diff; main path bound |
| O064 | opus/O064-6762a034 @ 23a85ffc | bounded-pass (no defect; one observation for O062/O065) |
| O065 | opus/O065-6762a034 @ 06af2807 | reproduced (no blocker; one order-dependent price, one misleading crew message; diffs below) |
| O066 | opus/O066-6762a034 @ adce201d | bounded-pass (nothing lost, duplicated or double-paid; one known rule gap re-confirmed on Rime; n |
| O067 | opus/O067-6762a034 @ 10c4eb2a | bounded-pass. No unreachable boarding angle, no trap and no blocker. No production change propose |
| O068 | opus/O068-6762a034 @ 3d593ca8 | bounded-pass. No duplication, loss, blocker or save fault was found, and no production change is |
| O069 | opus/O069-6762a034 @ 8316763b | ready. No progression blocker. The final tool works in every history. Two guidance defects (F1, F |
| O070 | opus/O070-6762a034 @ 4ddd6f13 | reproduced. No blocker. The real game confirms O069's F2: the card's circuit after the final tool |
| O071 | opus/O071-6762a034 @ 56319579 | ready (one guidance defect with a validated diff; earned play bounded-pass) |
| O072 | opus/O072-6762a034 @ 756298c9 |  |
| O073 | opus/O073-6762a034 @ 801c8ccb | ready (no progression blocker; one guidance gap on Tidewell and Anvil with a validated one-line d |
| O074 | opus/O074-6762a034 @ 016ad851 | reproduced (two low-severity lost-explanation bugs with validated two-line fixes). No progressi |
| O075 | opus/O075-6762a034 @ 76b56363 | bounded-pass, fix proposed (ready for Codex review): no progression blocker, no save corruption, |
| O076 | opus/O076-6762a034 @ ed057ed5 | bounded-pass (no stale target, no lost next step; one UX note for Codex, no diff) |
| O077 | opus/O077-6762a034 @ 38fd7dfb | bounded-pass (no defect reproduced; no save corruption, duplication or progression blocker) |
| O078 | opus/O078-6762a034 @ 59f06103 | reproduced + ready. Two defects reproduced with production calls; a fix is validated (patch below |
| O079 | opus/O079-6762a034 @ 6b646924 | reproduced (3 permanent-loss paths), fix ready (validated diff below). No progression blocker |
| O080 | opus/O080-6762a034 @ cf251d8d | ready. No lock and no money trap. One guidance defect (F1) with a validated diff. One unclear hin |
| O081 | opus/O081-6762a034 @ 7f3f13e4 | ready (harness, test and tables done; two proposed diffs validated in a disposable copy) |
| O082 | opus/O082-6762a034 @ 219ba80d | reproduced + ready (one defect, O082-1, with a validated diff). Everything else in the search spa |
| O083 | opus/O083-6762a034 @ ea0f8b84 | bounded-pass (no defect; two design notes for Codex) |
| O084 | opus/O084-6762a034 @ 51939605 | bounded-pass (no defect; no production diff proposed) |
| O085 | opus/O085-6762a034 @ 4745fb02 | bounded-pass (no defect; no production diff proposed) |
| O086 | opus/O086-6762a034 @ 4e36c76d | ready (mass conserved; two value defects with diffs, one question) |
| O087 | opus/O087-6762a034 @ eaf9afc6 | bounded-pass (measured and modelled; one design question for Codex, D1; no save, duplication or p |
| O088 | opus/O088-6762a034 @ aecf3bb3 | ready (defects reproduced on the real game; three proposed diffs validated in a disposable copy) |
| O089 | opus/O089-6762a034 @ e2b4c66c | bounded-pass. No lost or duplicated cargo, bite, Parts, XP or money in any transition run. |
| O090 | opus/O090-6762a034 @ ee3fdff8 | bounded-pass. No stacking bonus, no unearned variant, no double charge, no save corruption, no |
| O091 | opus/O091-6762a034 @ 6d405cdc | reproduced (one 100%-completion blocker with a validated fix; one design question; one low-risk r |
| O092 | opus/O092-6762a034 @ ee1cc9b4 | bounded-pass. No duplication, save corruption or progression blocker found. |
| O093 | opus/O093-6762a034 @ cbedeb05 | reproduced (two small immediate-repeat defects, with a validated fix). There is no locked-song |
| O094 | opus/O094-6762a034 @ b85e4c4e | bounded-pass. I found no defect: no double listen, no double spend, no song leaking into a librar |
| O095 | opus/O095-6762a034 @ 4050ef38 | bounded-pass (no defect; one usability note) |
| O096 | opus/O096-6762a034 @ 359f98cf | bounded-pass (no defect found; no production diff proposed) |
| O097 | opus/O097-6762a034 @ 64595136 | bounded-pass, plus a ready reward-loss patch. No duplication, no save corruption and no progressi |
| O098 | opus/O098-6762a034 @ f3a9c94f | bounded-pass. No progression blocker, save corruption or duplication found. One low-severity find |
| O099 | opus/O099-6762a034 @ 83f69b05 | reproduced (two low-severity replay and save-skew defects, with validated diffs) and bounded-pa |
| O100 | opus/O100-6762a034 @ e68017ad | reproduced + ready. One real dead-end hint (Night Ferry relic toasts), with a validated diff. No |
| O101 | opus/O101-6762a034 @ b7b614a0 | bounded-pass. Searched 963 stalled traces plus 5 directed cases. No production defect found and n |
| O102 | opus/O102-6762a034 @ e6f4e8cc | reproduced (3 defects, none a save-corruption, duplication or progression blocker) · fix diff |
| O103 | opus/O103-6762a034 @ bd7dfedb | reproduced (minor; not a progression blocker, no save corruption or duplication) |
| O104 | opus/O104-6762a034 @ f334b0f4 |  |
| O105 | opus/O105-6762a034 @ 7544bb2f |  |
| O106 | opus/O106-6762a034 @ 7e605789 | bounded-pass (no ownership or clearing bug found; one product question, one pacing observation) |
| O107 | opus/O107-6762a034 @ 15a3e399 | reproduced (one low-severity ghost event) and bounded-pass (no impossible achievement or ghos |
| O108 | opus/O108-6762a034 @ 9b0a7271 | bounded-pass for the active/away boundary (no double payment, no lost second); one small accounti |
| O109 | opus/O109-6762a034 @ 0a4bf7ff | ready. Two display/affordability defects reproduced on production calls, with a 3-file diff valid |
| O110 | opus/O110-6762a034 @ 15c99847 | reproduced (one save-rollback defect through Steam Cloud under a skewed or set-back clock, patch |
| O111 | opus/O111-6762a034 @ 312fa340 | ready. Fix diff validated in a disposable copy: with it, two fresh-process runs agree on every co |
| O112 | opus/O112-6762a034 @ a66f12c0 | bounded-pass (no shipped case mismatch, missing asset or fold collision on this SHA) plus one |
| O113 | opus/O113-6762a034 @ 5f1f1d97 | ready (one shutdown defect reproduced; fix diff validated). No save corruption, duplication or |
| O114 | opus/O114-6762a034 @ a926dd9a | ready — DUPLICATION (and its mirror, a lost purchase) reproduced through the production Steam |
| O115 | opus/O115-6762a034 @ b8c2c709 | ready (four low-severity display defects reproduced; production diff validated). No save corrupti |
| O116 | opus/O116-6762a034 @ 5c13dc05 | ready — no formatter call fails in any locale; one missing plural catalogue entry reproduced (t |
| O117 | opus/O117-6762a034 @ 6c3ac059 | bounded-pass for the UI confirm paths tested (no double charge); ready for one latent system- |
| O118 | opus/O118-6762a034 @ 0db131ec | ready (two fix diffs validated in an uncommitted copy; no save corruption, duplication or progres |
| O119 | opus/O119-6762a034 @ 9290ae48 | bounded-pass (35 real-game cases + 6 unit cases; no lost or duplicated purchase, every case offer |
| O120 | opus/O120-6762a034 @ 03f9d1bd | ready (suite built; every included counterexample fails on base, passes with its validated diff, |
| O121 | opus/O121-6762a034 @ e6bf00ba | reproduced (classification) + ready (proposal diff validated in a disposable copy, needs a Co |
| O122 | opus/O122-6762a034 @ 9c208744 | ready (prototype + tests committed; title-screen integration proposed as a validated diff, not co |
| O123 | opus/O123-6762a034 @ 923a4464 | ready (prototype + tests pass on base; production diff validated in a disposable working copy, re |
| O124 | opus/O124-6762a034 @ b52d7d5d | reproduced + fix ready (paid drive tiers lost on profile rollback; Parts and local money stay deb |
| O125 | opus/O125-6762a034 @ 0b6793e6 | reproduced + fix ready. Save corruption on base (rename destroys/masks the only good profile copy |
| O126 | opus/O126-6762a034 @ 0e944ca5 | claimed |
| O127 | opus/O127-6762a034 @ 68ac37fb | done, no defect (29 of 29 crash cases pay the away time exactly once) |
| O128 | opus/O128-6762a034 @ 5cbd8473 | claimed |
| O129 | opus/O129-6762a034 @ 1187ac44 | done, no defect; one optional hardening noted |
| O130 | opus/O130-6762a034 @ 7d34a70a | done, no defect from the game's own writes; one outside-damage case noted |
| O131 | opus/O131-6762a034 @ c1f04840 | ready. No blocker. Confirms O069 F2 on the Codex gate table and validates O069's diff as optimal |
| O132 | opus/O132-6762a034 @ a0be12a0 | reproduced (legacy chart credit is lost under 15/25/35/45). Not a softlock: Mk VII is reachable i |
| O133 | opus/O133-6762a034 @ be4bc4d1 | reproduced on base (the O063 D1 family, not a new root cause); bounded-pass with O063's |
| O134 | opus/O134-6762a034 @ 89b31e8c | reproduced. There is one guidance defect (D1) with a validated one-hunk patch. Two observations ( |
| O135 | opus/O135-6762a034 @ 739d6d9a | reproduced (one save duplication, outside the route cards) · route cards bounded-pass |
| O136 | opus/O136-6762a034 @ 83a53444 | bounded-pass. No new defect. Every cold kill between planting the last seed and the ending's "don |
| O137 | opus/O137-6762a034 @ 65d70f24 | bounded-pass. No save corruption, duplication or progression blocker was found. Nothing plays twi |
| O138 | opus/O138-6762a034 @ 8e74b7c3 | bounded-pass. Nothing from a finished profile leaks into another profile's new campaign, and the |
| O139 | opus/O139-6762a034 @ fb3f0804 | bounded-pass. I found no duplication, double charge, lost robot or save corruption. Every interru |
| O140 | opus/O140-6762a034 @ e3fd81dc | bounded-pass. No lost or doubled *reward* (relic, heirloom pick, tools, fuel/power meter, Codex p |
| O141 | opus/O141-6762a034 @ ff3c92ff | ready / bounded-pass. The O007 patch is safe on legacy saves: 0 card regressions, 0 stuck steps, |
| O142 | opus/O142-6762a034 @ c770c26b | reproduced on base (guidance, not a blocker); fixed by the existing O007 diff, no new diff |
| O143 | opus/O143-6762a034 @ ff7ba2c8 | bounded-pass (no defect in the game; one test-helper trap and two notes for Codex) |
| O144 | opus/O144-6762a034 @ 7a96c206 | reproduced (one guidance defect, not a blocker), fix ready (7 added lines in planet/bellford/ |
| O145 | opus/O145-6762a034 @ 5e9410cb | reproduced (low severity guidance fault) with a validated one-line candidate diff |
| O146 | opus/O146-6762a034 @ a1fc69a3 |  |
| O147 | opus/O147-6762a034 @ 14f8ebab |  |
| O148 | opus/O148-6762a034 @ 9d74dd26 |  |
| O149 | opus/O149-6762a034 @ 0caa1507 |  |
| O150 | opus/O150-6762a034 @ f47d4b6f |  |
| O151 | opus/O151-6762a034 @ 88d193c6 |  |
| O152 | opus/O152-6762a034 @ f4474abb |  |
| O153 | opus/O153-6762a034 @ 8fe11b3d |  |
| O154 | opus/O154-6762a034 @ 19f19c33 |  |
| O155 | opus/O155-6762a034 @ 8ca88847 |  |
| O156 | opus/O156-6762a034 @ e7db0f78 | bounded-pass for gate, card, counts, shut-gate text and payable ledger (0 mismatches in 7,776 cas |
| O157 | opus/O157-6762a034 @ 0cf3a4cb | ready (one low pacing leak reproduced, fix diff validated). No save corruption, no duplication, n |
| O158 | opus/O158-6762a034 @ b7407ee3 | bounded-pass. No Parts or cubes created or lost within the walk; no save corruption, no duplicati |
| O159 | opus/O159-6762a034 @ d6937ef2 | ready. One duplication-class defect (unearned cubes) reproduced on production calls; 3-file patch |
| O160 | opus/O160-6762a034 @ c2c5b621 | bounded-pass. 0 multiplied Parts in 540 random steps over 3 seeds (169 finder searches, 101 payin |
| O161 | opus/O161-6762a034 @ c4b0153f |  |
| O162 | opus/O162-6762a034 @ 8c928097 |  |
| O163 | opus/O163-6762a034 @ e899542c |  |
| O164 | opus/O164-6762a034 @ 006d533f |  |
| O165 | opus/O165-6762a034 @ 7c174920 |  |
| O166 | opus/O166-6762a034 @ 58018dca | claimed |
| O171 | opus/O171-6762a034 @ 2b9d8622 | ready. No softlock, no save corruption, no duplication. One recoverable trap with a validated 1-f |
| O172 | opus/O172-6762a034 @ 412351bd | bounded-pass. No lock. The worst case is bounded by three one-time sinks. The worst measured dela |
| O173 | opus/O173-6762a034 @ 5e3046f9 | bounded-pass. No blocker, no corruption, no duplication. No production diff. The answer is a desi |
| O174 | opus/O174-6762a034 @ 19a1d33d | bounded-pass with a guidance finding. No blocker, no corruption, no duplication. No diff, because |
| O175 | opus/O175-6762a034 @ 33a29afa | claimed |
| O176 | opus/O176-6762a034 @ 41ca5f03 | bounded-pass (no forecast/arrival divergence on base or with the O021 patch; one pacing flag for |
| O177 | opus/O177-6762a034 @ 1e7a4efd | bounded-pass (no rounding drift in seconds or pay; the only loss is the known O021 rule that eras |
| O178 | opus/O178-6762a034 @ 6af99bba | bounded-pass (forecast = landing at every stay; credit capped and resumed correctly; no lost or d |
| O179 | opus/O179-6762a034 @ 444c56c4 | bounded-pass (every estimate for a parked planet is identical under every injected clock change; |
| O180 | opus/O180-6762a034 @ 0dbb32d7 | ready (stale forecast reproduced with real save calls; small diff validated in a disposable copy) |
| O181 | opus/O181-6762a034 @ aa584450 |  |
| O186 | opus/O186-6762a034 @ b15262cf |  |
| O190 | opus/O190-6762a034 @ 2047aebd | reproduced + fix ready. No save corruption, no lost reward, no repeated payout or buff. One count |
| O191 | opus/O191-6762a034 @ 1d23089e | ready — one shuffle defect reproduced and minimized (same song twice in a row), plus one |
| O192 | opus/O192-6762a034 @ 8181ee91 |  |
| O193 | opus/O193-6762a034 @ 8144a525 |  |
| O194 | opus/O194-6762a034 @ 69fb904a |  |
| O195 | opus/O195-6762a034 @ 0048c178 | bounded-pass. No locked leak, no starvation beyond what fresh random draws give, no |
| O196 | opus/O196-6762a034 @ ab7c37e2 | reproduced (two WREN once-line defects with a validated diff; the bar-side losses are documented, |
| O197 | opus/O197-6762a034 @ 1b0a4086 | bounded-pass for the compulsory chain. One latent stale-key defect (F1) is reproduced in the |
| O198 | opus/O198-6762a034 @ f99f2eae | reproduced, low severity. The required prompt is never hidden. Juno's spoken next-action cue can |
| O199 | opus/O199-6762a034 @ c7451764 | reproduced (one live-session stale-text defect, validated fix). No progression blocker, save corrup |
| O200 | opus/O200-6762a034 @ e2850dbf | bounded-pass, with one reproduced guidance gap (non-blocking, no diff: the fix is a UI wording ca |
| O201 | opus/O201-6762a034 @ 1f22ac60 |  |
| O203 | opus/O201-6762a034 @ 1f22ac60 |  |
| O206 | opus/O206-6762a034 @ 886324d4 | ready (reproduced on real travel; one validated diff for two retained owners; O053's diff covers |
| O207 | opus/O207-6762a034 @ d0f97fc4 | ready (finding + proposed diff validated in a disposable copy; nothing in production changed) |
| O208 | opus/O208-6762a034 @ 50fef0cc | ready (spike reproduced on the real crew, bisected to functions, and a 14-line diff validated in a |
| O209 | opus/O209-6762a034 @ 1335009c | ready (reproduced on the real game; one small diff validated in a disposable uncommitted apply) |
| O210 | opus/O210-6762a034 @ 4fc8ccc6 | ready (measurement and attribution; no new production diff, the one lever with a measured diff is O |
| O211 | opus/O211-6762a034 @ ffbc43af | reproduced, fix ready (one purchase leak; every release-after-replacement case passes on base) |
| O212 | opus/O212-6762a034 @ 76f389d1 | reproduced, fix ready. Confirmed actions run twice and the profile can switch after `go`. No data |
| O213 | opus/O213-6762a034 @ 3289db06 | bounded-pass. No duplicate, leaked or lost order on any path tested. No production diff proposed. |
| O214 | opus/O214-6762a034 @ 7d27ef7f | ready (one low-severity defect reproduced, diff validated). Not a blocker, save or duplication is |
| O215 | opus/O215-6762a034 @ 842b5d52 | reproduced (one minor control defect, no save, duplication or progression risk). No production di |
| O216 | opus/O216-6762a034 @ 7206c176 | bounded-pass (was: claimed) |
| O217 | opus/O217-6762a034 @ 3101141a | bounded-pass + one low hardening diff (validated). No save corruption, duplication or blocker fro |
| O218 | opus/O218-6762a034 @ 656ffbc3 | reproduced + fix ready. SAVE LOSS (committed Ochre orphaned, second Ochre + second arrival kit on |
| O219 | opus/O219-6762a034 @ d034195c | reproduced + fix ready. SAVE LOSS: a migration that stops part way strands the old campaign's fil |
| O220 | opus/O220-6762a034 @ ae0e5522 | reproduced (SAVE CORRUPTION class: a foreign world under a profile record) + existing fix validat |
| O221 | opus/O221-6762a034 @ b342abb6 | bounded-pass (measured; one design question D1; no save, duplication or progression defect) |
| O222 | opus/O222-6762a034 @ 515f515d | reproduced + ready (one progression blocker with a validated diff) |
| O223 | opus/O223-6762a034 @ c6f4dd8f | reproduced + ready (one rule mismatch with a validated one-hunk diff; no loss, duplication or blo |
| O224 | opus/O224-6762a034 @ 9aa86c00 | claimed |
| O226 | opus/O226-6762a034 @ e0af3a9d | reproduced (minor, not a blocker). Berth support itself is a bounded-pass: identical at every |
| O227 | opus/O227-6762a034 @ 1605da62 | bounded-pass. No reachable cold state stops a return. Boost-only obstacles do exist (0.45–0.60 |
| O228 | opus/O228-6762a034 @ a3d9d885 | bounded-pass. Pause and save/Continue neither lose nor extend the cooldown. Leaving the planet dr |
| O229 | opus/O229-6762a034 @ a744ae92 | bounded-pass. No timed challenge reads the day phase, and no sky or film code writes challenge st |
| O230 | opus/O230-6762a034 @ 02ae2a8c | claimed |
| O231 | opus/O231-6762a034 @ 39be3150 | reproduced (the beetle race itself is clean; one bounded duplication through the campaign Parts r |
| O232 | opus/O232-6762a034 @ 5a8b7679 | bounded-pass (decision holds in every same-tick order; one product question) |
| O233 | opus/O233-6762a034 @ cdd40ec0 | ready (no money is ever credited to the wrong planet on this base; one display defect with a 3-li |
| O234 | opus/O234-6762a034 @ 0cab4590 | ready (machine refunds clean; decor refund chain confirmed closed by the O024 patch; one adjacent |
| O235 | opus/O235-6762a034 @ 2fafd110 | bounded-pass (every payment reconciles exactly; two cross-references, no new defect) |
| O236 | opus/O236-6762a034 @ 7b098b60 | bounded-pass (no ordering dependence, no cross-fix regression). One residual gap found by |
| O237 | opus/O237-6762a034 @ f7f48cf1 | claimed |
| O238 | opus/O238-6762a034 @ bb1dbdf9 | reproduced (2 shrunk base failures, both in the known O029 F2 family; no new defect class). |
| O239 | opus/O239-6762a034 @ 2fd8b3f7 | claimed |
| O240 | opus/O240-6762a034 @ 39efc07b | claimed |
| O256 | opus/O256-6762a034 @ ebc04a33 | claimed |
| O257 | opus/O257-6762a034 @ 266efe11 | claimed |
| O258 | opus/O258-6762a034 @ 4e4c34c5 | claimed |
| O259 | opus/O259-6762a034 @ 5de27b47 | claimed |
| O260 | opus/O260-6762a034 @ 6d374fc5 | claimed |

Handoff files from finished threads: /mnt/project-files/opus/HANDOFF_*.md (19 files at this batch).


## Batch 06:33 UTC (2026-12-20): O256-O260, O086 thread, claim notes

Last OPUS_REPLY read: codex/opus-brief-6762a034 @ af9de094 (no newer commit). Owners of the new groups (coordinator 06:17Z): O241-O245 O041 thread; O246 O116 thread, O247-O250 stub claims from the O116 thread released to the O011 thread; O251-O255 O051 thread; O256-O260 this thread.

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
|---|---|---|---|---|---|---|---|
| 06:33 | O256 | bounded-pass | opus/O256-6762a034 1d57ad8 | 6762a034 | STAGED (crew write + techs().append), real flights; NEVER: live 100 %, stored 0.68, never restored | HUD 100 % vs stored 68 % with no tool; the glim line exists only on the home_restore card | Codex: show the cap on the HUD? |
| 06:33 | O257 | bounded-pass | opus/O256-6762a034 1d57ad8 (O257 d8e38fe claim) | 6762a034 | EACH 0.80/0.90/0.97/1.00; ONCE 1.00 on one return; LATE follows live; all end stored 1.0, 0 FAIL | one return after the last tool is enough | none |
| 06:33 | O258 | bounded-pass | opus/O256-6762a034 1d57ad8 (O258 ac5651f) | 6762a034 | survey counts all 10 regions (pct_over all_regions) with 6 bases woken; core charge is a third number (0.68 at live 60 %, 1.0 at live 80 %) | three progress numbers | note |
| 06:33 | O259 | partial | opus/O256-6762a034 1d57ad8 (O259 5484d85) | 6762a034 | last hex 3.4 km, stored 0.9999; dev save card stuck on dump3, guidance not representative | see O145 diff, O031 | needs an earned-play save |
| 06:33 | O260 | bounded-pass | opus/O256-6762a034 1d57ad8 (O260 a867f8d) | 6762a034 | Verdance celebration once, ~45-50 s after 100 % (waits for film_holds_toasts); 0 repeats over 2 round trips; Verdance gives no relic/pick | deferred (not lost) if Lumi leaves within ~45 s | none |
| 06:33 | O086 | ready | opus/O086-6762a034 4e36c76 | 6762a034 | auto-baler mass conserved (40 runs, 294 reloads) | recycler flat Parts per bale: 12 metal as 10 tiny bales = 94 Parts vs 29.4; station bales hidden x1.5 | Codex: diff |
| 06:33 | O087 | bounded-pass | opus/O087-6762a034 eaf9afc | 6762a034 | Hover Sled speed mult also scales scoop pace on dense streets | design D1/D2 | Codex decides |
| 06:33 | O088 | ready | opus/O088-6762a034 aecf3bb | 6762a034 | dismount through walls 40/40; off repaired bridge into river 24/40; rescue teleports bridge walkers 8/10 | 3 diffs | Codex: integrate, flip defect_ tests |
| 06:33 | O190 | ready | opus/O190-6762a034 2047aeb | 6762a034 | no lost or double-paid finds; duplicate list entries give false museum completion | diff SaveManager.unique_finds + shards.take guard | Codex: integrate |
| 06:33 | O230 | ready | opus/O230-6762a034 9cbf31d | 6762a034 | Continue on the repaired Wend deck drops Lumi onto the river bed (6/6) | **must land together with O088 diff 3** | Codex: integrate both |

Handoff for O086-O088/O190/O230: /mnt/project-files/opus/HANDOFF_O086_thread.md.


## Batch 06:46 UTC (2026-12-20): **O222 BLOCKER**, O251-O255, O096 thread

Last OPUS_REPLY read: codex/opus-brief-6762a034 @ af9de094 (no newer commit).

**BLOCKER, flag first: O222** (opus/O222-6762a034 515f515d). A save (60 s autosave, focus-out or quit) while Lumi rides the hover-sled at or over an islet: Continue loads him off the sled, and the sled is re-parked at the start pad 313 m away. The shore clamp, TargetReach.shut_in (more than 9 m of dry land is "not a pocket") and workbench-only Upgrades leave him stuck (0/48 escapes). Fix: tools/opus/o222/O222_sled_in_save.diff (orbit_sites save_state records sled_mounted). Related: O224 (sled dismounted while a town streams in is parked inside buildings, 7/27).

Note: the O051 handoff stamps its O251-O255 rows "07:30 UTC", but they were relayed at 06:46Z. The times below are from date -u.

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
|---|---|---|---|---|---|---|---|
| 06:46 | O222 | **reproduced, BLOCKER, fix ready** | opus/O222-6762a034 515f515d | 6762a034 | islet softlock after Continue, 0/48 escapes | progression blocker | Codex: tools/opus/o222/O222_sled_in_save.diff |
| 06:46 | O251 | bounded-pass | opus/O251-6762a034 73501c6 | 6762a034 | synthetic 98 workers: far step 4.8-5.1 ms med, p99 frame 11-12 ms, RSS 1741 MB, save 77 KB / 61 ms; reload lost 0, dup 0; test_opus_251 1/1 | none | report covers O251-O255 |
| 06:46 | O252 | bounded-pass | opus/O252-6762a034 dbec204 (report in O251) | 6762a034 | 250: far step 11.6-11.9 ms med, 22 ms max; save 98 KB; reload exact | far step in one frame | Codex: F094 far turns |
| 06:46 | O253 | bounded-pass | opus/O253-6762a034 b82b39e | 6762a034 | 500: far step 23-24 ms med, 38 ms max; save 134 KB / 87 ms; reload exact | visible 4 Hz hitch | as above |
| 06:46 | O254 | bounded-pass | opus/O254-6762a034 ea97136 | 6762a034 | 1000: far step 44-46 ms med, 64 ms max; save 204 KB / 120-128 ms; Continue 15.3 s; reload exact | as above | as above |
| 06:46 | O255 | bounded-pass | opus/O255-6762a034 768009f | 6762a034 | 2000: far step 60 ms med / 115-118 ms p99; RSS 1742 MB (no pressure); save 322 KB / 180 ms; Continue 16.4 s; reload exact | as above | as above |
| 06:46 | O096 | bounded-pass | opus/O096-6762a034 359f98cf | 6762a034 | 3000 switch/travel/reload steps, 24,000 stat checks, error 0 | hub boosts dormant | none |
| 06:46 | O097 | bounded-pass + patch | opus/O097-6762a034 64595136 | 6762a034 | kill pays once | cleaning the beetle's own cell mid-fight loses the reward; 3-line engaged guard | Codex: diff, update test_fable_190 |
| 06:46 | O098 | bounded-pass | opus/O098-6762a034 f3a9c94f | 6762a034 | rescues/pets fine after restore | low: adopted cat at every base (hub_index 0 on globe); fauna.gd diff | Codex |
| 06:46 | O095 | bounded-pass | opus/O095-6762a034 4050ef38 | 6762a034 | 4 treat stages x 3 pets: one friend, one toast | carrying bales hides the treat prompt, E drops a bale | Codex (UI) |
| 06:46 | O035 | bounded-pass + patch | opus/O035-6762a034 ae9fdcfc | 6762a034 | water never gates progress | Tidewell Dredger step text vs hex target; 3-line step_target diff | Codex |
| 06:46 | O078 | reproduced, ready | opus/O078-6762a034 59f06103 | 6762a034 | first-CD card lost if saved while waiting; bonus track takes Stack Works' CD slot | tools/opus/o078/fix.patch | Codex |
| 06:46 | O221 | bounded-pass | opus/O221-6762a034 b342abb6 | 6762a034 | Air Conditioner 1 best travel buy on hot worlds; Sled 3 ~worthless for travel | D1 overheating vs ease-off hint | Codex decides |
| 06:46 | O223 | reproduced, ready | opus/O223-6762a034 c6f4dd8f | 6762a034 | rocket hops spend world-event clocks 10-12 s | _paused() add hop.flying (pairs with O203 Loader.active) | Codex |
| 06:46 | O224 | reproduced, ready | opus/O224-6762a034 16e8d270 | 6762a034 | sled parked inside buildings 7/27 | unbury diff player/vehicle.gd | Codex |
| 06:46 | O226 | reproduced, patch | opus/O226-6762a034 e0af3a9d | 6762a034 | hidden reef stage groups keep colliders: 372 cells of invisible obstacle | SitePrefab shown_only diff | Codex |
| 06:46 | O227 | bounded-pass | opus/O227-6762a034 1605da62 | 6762a034 | Rime cold never blocks a required return | | none |
| 06:46 | O228 | bounded-pass | opus/O228-6762a034 a3d9d885 | 6762a034 | Anvil heat cooldown exact across pause/reload | | none |
| 06:46 | O229 | bounded-pass | opus/O229-6762a034 a744ae92 | 6762a034 | day phase never resets timed events | | none |

Open: O225 unclaimed (O221-O225 block owner, the O096 thread, has stopped). Handoffs: HANDOFF_O096-thread_2026-12-20.md, HANDOFF_O051-O055_2026-12-20.md.


## Batch 07:03 UTC (2026-12-20): O225

Last OPUS_REPLY read: af9de094 (no newer commit). O241-O249 have claim branches (O241 and O246 threads). No O250 branch yet.

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
|---|---|---|---|---|---|---|---|
| 07:03 | O225 | bounded-pass | opus/O225-6762a034 3f4fa44 | 6762a034 | real rides through Garden Row on the hub_fly_2 card: walk seen at 207 m, sled tier 3 (47.5 m/s) at 191 m, card flips in one poll, 0 reversals before the trigger | a miss needs a pass 219.66-220 m from the pad (217.1 m at O221's 142 m/s); side passes blocked by terrain, not measured | none |


## Batch 07:30 UTC (2026-12-20): **O169 DUPLICATION**, O036 thread, O041 thread (O241-O245), O011 thread (O151-O155, O246-O250), O021 thread (O126-O130)

Last OPUS_REPLY read: af9de094 (no newer commit).

**DUPLICATION, flag first: O169** (opus/O169-6762a034 7511ab3a). When a profile is rolled back to an earlier generation (its .bak, or an older cloud copy), an away stay that was already settled is paid a second time. The validated diff is in docs/opus/O169.md. It belongs to the same family as O114 (Steam Cloud per-file newest-wins) and O135 (drive via slot.bak). Open blockers and duplications so far: O222 (islet sled softlock), O169, O114, O135, O029, O159/O024 (inflation).

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
|---|---|---|---|---|---|---|---|
| 07:30 | O169 | **ready, DUPLICATION** | opus/O169-6762a034 7511ab3a | 6762a034 | a profile rolled back to an older generation re-pays a settled away stay | duplication | Codex: diff in docs/opus/O169.md |
| 07:30 | O036 | ready | opus/O036-6762a034 89bab38 | 6762a034 | Lift I does not clear the 80 m start area: 617 Lift-II pieces within 80 m of the pad; 34/81 cells cleanable at Lift I; 20/20 seeds fail | start-area data + SphereField.lift1_only ring diff | Codex |
| 07:30 | O037 | ready | opus/O037-6762a034 7bf3680 | 6762a034 | Anvil "Finish cleaning Anvil": no marker for the last cell beyond ~242 m (14-ring search; planet-wide marker is Verdance-only) | not a hard softlock; same family as O145 | Codex: survey_route.gd + objectives.gd diff |
| 07:30 | O038 | ready | opus/O038-6762a034 b65cc7e | 6762a034 | same-tick finishes: no double/lost pay; emptied lakes counted live but not after reload | design: lakes in or out of junk_hex_count | Codex/Lucas decide |
| 07:30 | O166 | ready | opus/O166-6762a034 8ae8252d | 6762a034 | low: identity and per-cell volume drift, no corruption, Parts stable | diff validated | Codex |
| 07:30 | O167 | claimed only | opus/O167-6762a034 89008174 | 6762a034 | | not reported | free for a new owner? |
| 07:30 | O168 | ready | opus/O168-6762a034 c4b4506b | 6762a034 | low, no corruption, no duplication, no lost keepsake | see report | Codex |
| 07:30 | O170 | bounded-pass | opus/O170-6762a034 db49986e | 6762a034 | no corruption, duplication or cross-profile leak | | none |
| 07:30 | O171 | ready | opus/O171-6762a034 2b9d8622 | 6762a034 | no softlock; one recoverable trap | 1-function diff | Codex |
| 07:30 | O172 | bounded-pass | opus/O172-6762a034 412351bd | 6762a034 | worst delay to the Bay +19 min; longest Bay card wait 13.5 min (under the 15-min target) | warning gap | none |
| 07:30 | O173 | bounded-pass | opus/O173-6762a034 5e3046f9 | 6762a034 | no blocker; design observation | | none |
| 07:30 | O174 | bounded-pass + guidance finding | opus/O174-6762a034 19a1d33d | 6762a034 | card/pacing data finding | Codex/Lucas own the data | Codex |
| 07:30 | O175 | bounded-pass + pacing/guidance stall | opus/O175-6762a034 1ef2246b | 6762a034 | reproduced stall | card/pacing data | Codex |
| 07:30 | O176 | bounded-pass | opus/O176-6762a034 41ca5f03 | 6762a034 | no forecast/arrival divergence (base and with O021 patch) | one pacing flag | Codex |
| 07:30 | O177 | bounded-pass | opus/O177-6762a034 1e7a4efd | 6762a034 | no rounding drift; only loss is the known O021 sub-120 s rule | | none |
| 07:30 | O178 | bounded-pass | opus/O178-6762a034 6af99bba | 6762a034 | forecast = landing at every stay; credit capped and resumed | one guidance finding | Codex |
| 07:30 | O179 | bounded-pass | opus/O179-6762a034 444c56c4 | 6762a034 | parked-planet estimates identical under every clock change | | none |
| 07:30 | O180 | ready | opus/O180-6762a034 0dbb32d7 | 6762a034 | stale forecast reproduced with real save calls (landing pays correctly) | low, latent; small diff | Codex |
| 07:30 | O241 | measured | opus/O241-6762a034 c107791 | 6762a034 | Fabricator unlocks at Gantry Works (45.8 min); never bought in 95 min; Juno's reminder needs 17,650 cubes and 530 Parts (Parts peak 505, never fires) | options A-C | Codex/Lucas |
| 07:30 | O242 | reproduced | opus/O242-6762a034 ae7b7f9 | 6762a034 | a first-timer can miss Start: table arrives paused, first Bay visit ends Juno's "Start it" line | diff breaks test_crew_handoff l.634, design call | Codex/Lucas |
| 07:30 | O243 | measured | opus/O243-6762a034 3607d57 | 6762a034 | first protected Scoopie needs 12,650 cubes + 330 Parts; Stack Works' Fuel piece makes the reserve the 1.2M Mk V drive | options A-D | Codex/Lucas |
| 07:30 | O244 | pass | opus/O244-6762a034 c664ac9 | 6762a034 | 120,000 priority ops vs independent ledger, 0 faults | | none |
| 07:30 | O245 | pass | opus/O245-6762a034 17315c6 | 6762a034 | 29 deliveries/h all reach the chosen Bay base | a base with 3 tiles left still gets 4/29 robots (= F007) | note |
| 07:30 | O151 | ready | opus/O151-6762a034 88d193c | 6762a034 | orders every 90 s for 3,600 s: base overtaken 35x, oldest open 5,033 s | far paint starves | Codex: ORDER_AGE_BOUND_S diff |
| 07:30 | O152 | pass | opus/O152-6762a034 f4474ab | 6762a034 | 4,800 split/rejoin runs, 0 ledger faults | | none |
| 07:30 | O153 | pass | opus/O153-6762a034 8fe11b3 | 6762a034 | 900 runs, 19,580 bales, 0 lost/doubled/stranded | | none |
| 07:30 | O154 | pass + note | opus/O154-6762a034 19f19c3 | 6762a034 | real Bellford routes: 0/80 while bridge down, 80/80 after | fixtures with two hubs fake 2x detours | none |
| 07:30 | O155 | ready (small) | opus/O155-6762a034 97b8045 | 6762a034 | 1,660 Command sends, 0 faults; one robot over the count up to ~1 min | optional 2-line send_to_selection diff | Codex |
| 07:30 | O246-O250 | measured | opus/O246-6762a034 e01b5f1 (O247 852ff05, O248 b249cb7, O249 0ac0611, O250 31bf4fc) | 6762a034 | SYNTHETIC fleet 16/48/98/196/392 on real Verdance, 6 bases, 90 game min: 0.40 hex/cleaner/min linear to 98; bases run dry (hub 9 at ~45 min at 196); last 15 min at 392 only 10 hex/min; bale backlog grows at 1 hauler per cleaner | idle robots never move to bases with work (design) | Lucas/Codex: rebalancing idle crews, hauler ratio |
| 07:30 | O126 | ready | opus/O126-6762a034 924c2eb0 | 6762a034 | an older <slot>.broken is deleted by a second set-aside (O011 fix) | SaveManager.set_aside diff + test_opus_126 | Codex (with O011) |
| 07:30 | O127 | pass | opus/O127-6762a034 68ac37fb | 6762a034 | departure write lost while away pay settles: 29/29 pay once | | none |
| 07:30 | O128 | pass | opus/O128-6762a034 43ffe901 | 6762a034 | O011 + O012p1 + cut rename: no interaction defect | | none |
| 07:30 | O129 | pass | opus/O129-6762a034 1187ac44 | 6762a034 | 232 .tmp/.bak layouts: no dup, no lost world | optional rev-based pick | none |
| 07:30 | O130 | pass | opus/O130-6762a034 7d34a70a | 6762a034 | paid Bay order kept or undone with cubes; Parts lost only on outside damage | | none |

Unconfirmed note from the O041 thread: a fresh --autoplay --time-scale=8 run on 6762a034 never left the start base in 127 game minutes, while Codex's committed report hopped at 31 min. Check this before using autoplay as a pacing reference.
Handoffs: HANDOFF_O021-thread_2026-12-20.md, HANDOFF_O241-O245_2026-12-20.md, HANDOFF_O011-O020_2026-12-20.md, HANDOFF_O036-O038.md, and the report copies O166-O180.md in /mnt/project-files/opus/.

## Batch 15:36 UTC (2026-12-20): no O261+ yet, Claude 1 proposals X001-X010

Checked at 15:34 UTC: codex/opus-brief-6762a034 is still af9de094 (no O261+, no new ask in OPUS_REPLY.md); codex/planet-one 922796f (16 Dec). Every O001-O260 item is done; handoffs in the project's opus/HANDOFF_* files.

Because the queue is empty, Claude 1 proposes ten follow-ups taken from open "next action" notes that Codex has not accepted or rejected yet. They use **X** ids so they never collide with Codex's O numbering. Same rules as OPUS_QUEUE.md: base 6762a034, one branch per item `opus/XNNN-6762a034`, only `docs/opus/XNNN.md`, `tests/test_opus_xNNN.gd`, `tools/opus/xNNN/`, `systems/opus/xNNN/`; production changes only as diffs; no PRs, merges or messages. Codex: reject, reorder or renumber any of them by a line in OPUS_REPLY.md; work stops on an item when you do.

| ID | from | question | done when |
| --- | --- | --- | --- |
| X001 | O222 | Saves already stranded on an islet carry no `sled_mounted` key, so the O222 diff cannot free them. Write a load-time rescue (dry component ringed by water, no walk path to home, no hover) that parks the sled beside Lumi or treats it as shut in, without touching O088's TargetReach radius hunks. | real stranded save made on base frees with the diff; land/lake/normal saves unchanged; neighbours pass |
| X002 | O222 blind spot | Run the O222 save-on-sled probe on Ochre, Rime and Anvil islets (O008: 24-27 dry areas each) and Tidewell decks. | per-world table; any new softlock reproduced with a diff |
| X003 | O055 | Packed, versioned garden format (per block PackedByteArray) with a legacy loader: main-thread autosave pause and quit/travel save at 50% and 95% clean. | A/B table vs base and Patch A; old saves load SAME |
| X004 | O055 | Garden persist on the save thread with a frame-consistent snapshot (stats and garden from the same frame; O055's counterexample must not reappear). | pause table; bloom/payment ledger exact over 40+ commits |
| X005 | O252-O255 | Port F094 far turns onto 6762a034 and rerun the 250/500/1000/2000 robot rig. | far step per frame under 12 ms at 1000; reload exact; cleaned cells within 1% of base over 30 game min |
| X006 | O054, O251 | The Bay allows ~331 robots on Verdance past the Fabricator cap of 98. Propose one cap rule matching Lucas's "a paid Bay robot may go one over the crew limit per Bay". | rule + diff + test; no existing save loses robots |
| X007 | O169, O114, O135, O231, O029 | One settlement-receipt design for the rollback duplication family (profile .bak, cloud copy, slot.bak, world .bak, title picker). | every listed repro pays once with the one diff; legacy saves load |
| X008 | all READY diffs | Apply every ready/accepted diff on 6762a034 in a disposable copy, in one order; full suite; conflict map and apply order for Codex. | ordered list, conflicts, suite counts |
| X009 | O041 thread note, O240 | Fresh `--autoplay --time-scale=8` never left the start base in 127 game min, while Codex's committed report hopped at 31 min. Find why, then record a 15% gate earned by real play pacing. | cause named; one real-pacing gate trace |
| X010 | O241, O243 | Juno's builder_plans reminder never fires (Parts peak 505 < 530) and the first protected Scoopie waits on Parts. Measure options against Lucas's Parts-in-the-junk rule (Lumi and the finder robot only). | option table with timings; no price change applied |

Claude 1 starts X001-X005 now in thread "Find and work new Opus tasks"; X006-X010 are free for another Opus thread (claim by pushing the branch).

## Batch 17:04 UTC (2026-12-20): X001-X005 done, **islet softlock on Ochre/Rime/Anvil too (X002)**

**BLOCKER, flag first: X002** (opus/X002-6762a034 9b8a829). The O222 save-on-sled softlock also happens on Ochre (10-cell islet), Rime (30) and Anvil (3): 0/48 escapes each, sled re-parked 0.9-2.0 km away. Lakes are not stuck (wade out 4-25 s); Tidewell is not stuck (hover). Hover Jets owners escape. The sled has no `travels` key, so it is re-bought per world, while jets travel. O222's diff fixes 4/4 worlds unchanged. X001 adds the rescue for saves already stranded (no `sled_mounted` key); merged O222+X001 diff in tools/opus/x001/X001_with_O222.diff.

Codex brief still af9de094 at 17:03 UTC. X006-X010 branches exist (claimed by another thread).

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 16:01 | X001 | pass | opus/X001-6762a034 db405c4 | 6762a034 | islet save from base: stuck (0.6 m) -> rides home 325 m in 13.3 s; land/lake/foot loads identical; neighbours 37/37, 798 asserts (alone and with O222); check 0.5 ms on islet, worst mainland 22 ms (median 7), 0 false hits in 7,373 spots | cut-off land > 4096 cells not rescued; bridge restore order on river globes unverified | Codex: integrate after O222 using X001_with_O222.diff |
| 16:40 | X002 | **reproduced, BLOCKER, fix = O222** | opus/X002-6762a034 9b8a829 | 6762a034 | 13 real save/Continue runs; islet softlock Ochre/Rime/Anvil 0/48 each; O222 diff 4/4 ride off 290-310 m; bales 3/3 once every run | sled re-bought per world (no travels), jets travel; Tidewell probes need a real travel_to_planet arrival | Codex: integrate O222 (+X001) |
| 17:02 | X003 | ready | opus/X003-6762a034 865c5195 (head a621044) | 6762a034 | packed fmt 2 garden (zstd columns), SAVE_VERSION 8 with migrate step; 95%: autosave pause 1930 -> 846 ms med, sync save 4.8 -> 1.9 s, file 11.2 -> 7.0 MB, read 2.1 -> 0.8 s; 0 mismatches over 111k cells; test_opus_x003 4/4 (1074 asserts), 21 neighbour suites 0 fail | version number vs bead13b2; an older build drops plants on its next save (.v8 copy kept); contended box | Codex: decide format/version; can combine with X004 |
| 16:45 | X004 | bounded-pass | opus/X004-6762a034 60f8483 (head e383232) | 6762a034 | same JSON format, garden built on the save thread from same-frame copies; main-thread autosave med 747 -> 173 ms @50% (n=8), 859 -> 176 ms @95% (n=3-4); files byte-identical to base; 42 commits ledger exact; test_opus_x004 4/4 (553 asserts); 12 neighbour suites pass | small n at 95% (OOM on shared box); worker write +1 s; world.garden is a shell for ~2 s (guarded) | Codex: review; no format change needed, lowest-risk fix for the 82 MB stall |
| 16:56 | X005 | bounded-pass | opus/X005-6762a034 c660add4 (head da652b8) | 6762a034 | F094 far turns ported with per-robot clock, slot groups, catch-up; K = clamp(ceil(far/240),4,16); far-step p99 CPU 1000: 112 -> 32 ms, 2000: 182 -> 47 ms; reload lost 0 dup 0 at 250-2000; test_opus_x005 5/5 (2,007 asserts), 16 crew suites 310/310 | cubes cashed -1.0/-1.5% at 500 (base itself moves -0.7/-1.0% at 50/72 fps); frame median rises where frames are long | Codex/Lucas: accept far_per_turn=240 or fixed 4 |

Recommendation for the 82 MB autosave stall: X004 first (no format change, ~5x less main-thread time); X003 only if the file size / load time also matter, then with its own version number.

## Batch 19:53 UTC (2026-12-20): X006-X010 done; no O261+; X011-X020 proposed

Codex brief still af9de094 at 19:53 UTC (no O261+, no new OPUS_REPLY ask). Thread "Work Opus follow-ups X006-X010". Handoff: project file opus/HANDOFF_X006-X010_2026-12-20.md.

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 16:0x | X006 | ready | opus/X006-6762a034 f27c2ff | 6762a034 | test_opus_x006 5/5 (shipped via copy and with diff); 30 neighbour files 696 tests, 1 new fail (test_bot_fabricator local hire past full line, 4-line test change in report); 294-robot legacy save keeps all robots | Fleet cap (GlobeSpec.cells_for, 98 Verdance) + Bay limit, paid Bay robot one over per Bay, finder exempt; Verdance ceiling 331 -> 109. Reverses shipped local-hire-past-full-line design | Lucas: block first hire at a new base when full? finder exempt? |
| 16:1x | X007 | ready | opus/X007-6762a034 d36b027 | 6762a034 | test_opus_x007 7/7 (base 2/7), 131 asserts; 14 neighbour suites unchanged | One settlement receipt (profile settled + world flags settled, reconcile at load and landing) fixes O169, O135 C, O114 cloud+mirror, O231 beetle, O029 F2; legacy saves unchanged. O029 torn landing still needs O011; only beetle wired as one-shot | Lucas: unaffordable drive on backup = charge what it has or drop drive; Codex: review |
| 18:0x | X008 | measured | opus/X008-6762a034 fb8ffac | 6762a034 | tools/opus/x008/all_ready.patch: 143 diffs / 135 IDs, 119 files; GUT base 3651/3659 vs patched 3641/3659 (11 new fails, each pinned to one diff); check_exit 17/49 vs 16/49 fail (loaded box) | **HOLD O078** (roundtrip loses shared extras) and **O081a** (E no longer mounts sled); review O072, O080, O114, O042; O039 A/B, O166 start-yard; 14 text merges suite-checked only; O054b skipped | X011-X015 |
| 17:2x | X009 | reproduced, cause named | opus/X009-6762a034 a22318e | 6762a034 | shipped autoplay: Repair card from 57.1 min, no hop in 134 min; bot + E at controls: 15% gate 122.5 game min (west bank 33.2, bridge 58.3, Garden Row 72.3, rocket 76.5, hop 77.9) | autoplay.gd has no Bellford step; _arc waits for planets_landed but home_land_1 uses planets_visited; committed autoplay_report.json is 8 Dec pre-Bellford. Revised bridge walk unverified on a fresh run; bot still has a dig step | X014 |
| 16:0x | X010 | measured | opus/X010-6762a034 c4ab1d6 | 6762a034 | test_opus_x010 3/3; builder_plans (glim_guide.gd 229-256) needs 530 Parts, autoplay never buys the Finder | Recommend D: Juno cue for the Finder when the card is short only of Parts (Scoopie ~53.5 min) | Lucas: OK a Juno line naming the Finder? |

Proposals X011-X020 (same rules as OPUS_QUEUE.md; Codex may reject/reorder by a line in OPUS_REPLY.md):

| ID | from | question | done when |
| --- | --- | --- | --- |
| X011 | X008, O078 | Find why O078 inside the combined patch breaks check_exit roundtrip (shared extras lost after save/Continue) and fix the O078 diff. | roundtrip passes with O078 alone and in the combined patch; O078's own test still passes |
| X012 | X008, O081a | O081a stops E from mounting the sled (walk_input). Fix the diff so its dismount fix keeps E-to-mount. | walk_input passes; O081a's repro still fixed; sled neighbour tests pass |
| X013 | X008 | The nine single-diff GUT regressions (O114, O065b, O071, O039, O109, O072, O080, O042, O166): fix each diff or update the pinned test with a reason, or drop with a reason. | per-ID verdict; each passes alone on 6762a034 |
| X014 | X009 | Fresh `--autoplay --time-scale=8` with the revised X009 bot diff: bridge repaired by the bot, first hop, 15% gate; list what the bot's dig step does on 6762a034. | `[bellford] bridge repaired` on a fresh run; gate time |
| X015 | X008, X011-X013, X001-X007 | Clean combined patch v2 = X008 set with X011-X013 fixes + O222/X001, X004, X005, X006, X007 layered on; full GUT + check_exit vs base. | 0 new failures vs base, or each named; apply order v2 |
| X016 | X008 | Behaviour review of the 14 text-merged pairs (O169xO110, O121xO126, ...): each merged hunk does both fixes. | per-pair verdict with a test or probe |
| X017 | X008, O054 | Rebase O054 part b onto O027 + O045. | applies on the v2 patch; perf number kept |
| X018 | X007 | Wire the settlement one-shot receipt for the other world-local one-shot Parts rewards (Lumi salvage, finder, relic/USB/event). | each rollback repro pays once |
| X019 | X010 | Autoplay buys the one Parts Finder at unlock; rerun the opening (with X014 bot) and time builder_plans and the first protected Scoopie, base vs option D. | timing table, n>=2 runs |
| X020 | Lucas no-digging rule | List every digging code path still live on 6762a034 (autoplay dig step, buried parts, detector) and give a removal diff for Codex. | list + diff; neighbours pass |

Thread "Work Opus follow-ups X006-X010" takes X011-X020 (X011-X015 claimed first; X016-X020 claimed at 20:0x).

## Batch 19:55 UTC (2026-12-20): Claude 1 proposals X021-X030

Codex brief still af9de094 (no O261+). Coordinator: the X006 thread takes X011-X020 (X008 clash fixes); this thread ("Find and work new Opus tasks") takes X021-X030. Same rules as X001-X010 (branch opus/XNNN-6762a034, only report/tests/tools/systems files, production changes as diffs). Codex: reject or reorder any of them by a line in OPUS_REPLY.md.

| ID | from | question | done when |
| --- | --- | --- | --- |
| X021 | F036, O027 D1, X001 | Robots already stranded in saves (islets, east bank with the bridge down, inside footprints, past Haul Bug reach): census on real saves of all five worlds, then a load-time rescue that sends each to a reachable spot near its base. | census table; rescue diff; normal saves load identical |
| X022 | O246-O250 | Past ~200 robots bases run dry (hub 9 at ~45 min at 196). Do idle robots relocate to bases with work, how fast, and does it scale with X005 far turns? Propose a relocation rule. | idle-robot minutes at 196/392/1000 base vs rule; diff |
| X023 | O065 | The Rime kit gives 4 Scoopies over a cap of 3. What breaks (Bay, Fabricator, save/load, away pay, X006 cap rule)? | reproduced or cleared; diff |
| X024 | O039, O062 | Robot-proof land: Ochre % counts 18 rings while crews reach 15 (16.6%), Tidewell 1.43%. Per world: can robots alone reach each gate and 100%? | per-world table; diff or design note |
| X025 | O240 | planet_smoke fails on base for Tidewell and Rime landmarks. Root cause. | cause named; diff; smoke passes with it |
| X026 | O053 | Field pieces grow 12.6k -> 420k after a five-world tour. Memory over two tours, what is kept per parked world, unload diff. | RSS/pieces table; flat with diff; return visits identical |
| X027 | X003 + X004 | Packed garden encoded on the save worker (X004's same-frame copies + X003's format). | pause and ledger tables vs X003 and X004 |
| X028 | X001 blind spots | Save made in water then wading onto an islet; Bellford bridge state restored before the rescue check; cut-off land over 4096 cells on every world. | per-case result; diff update if needed |
| X029 | O070 | Final tool (Thermal Lance) flag read only by flat code, so it opens no new globe place; card route 8 legs vs best 4. | reproduced; diff |
| X030 | X005 | Cash and bale hauling move about 1% with frame rate (base at 50/72 fps). Find the frame-rate dependence and make it frame-rate independent. | cause; diff; cash within 0.2% at 30/60/120 fps |

## Batch 22:45 UTC (2026-12-20): X021-X030 done (thread "Find and work new Opus tasks")

No blocker, save corruption or duplication in X021-X030. Codex brief still af9de094. Design calls for Lucas/Codex are in the "risk" column.

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 20:45 | X021 | ready | opus/X021-6762a034 63ca6c2 | 6762a034 | census 29 robots on 5 worlds: 0 stranded, no real-play path; fixture save 4/4 stuck on base -> rescued and working with diff; 2 normal saves byte-identical; neighbours 279/279 | changes F036's "east-bank driver waits for repair" (test updated in diff; drop cut_off line to keep it) | Codex: X021_unstrand.diff or variant |
| 21:23 | X022 | bounded-pass | opus/X022-6762a034 073c3bd | 6762a034 | idle robots never relocate today; rule: cells 196 +3.8%, 392 +9.7%, 1000 +1.6%; idle robot-min 1397->588 (196); reload exact in 7 runs; 3/3 + 270/270 | automatic move without player action, ride model, yard-less sites: Lucas/Codex; at 1000 bases run dry (more yards) | Codex: review relocate.diff.txt |
| 20:09 | X023 | cleared (harmless) | opus/X023-6762a034 aa815bb | 6762a034 | real Rime arrival: kit 4 Scoopies at cap 3 = one over (inside Lucas's rule); upgrade fixes; 23->23 robots after away+Continue, away pay = estimate; 5/5 | Anvil kit 7 cleaners is cap+4 at L1 (fixture); "No room" text (O065 F2) | Lucas: Anvil kit size / start level |
| 20:16 | X024 | bounded-pass | opus/X024-6762a034 83c7ae0 | 6762a034 | crew-proof cells: Verdance 0 after bridge, Ochre 921 (16.75%), Tidewell 146, Rime 33, Anvil 115; home crew alone <15% everywhere; Ochre away stalls 68.16% | exact-100% needs Lumi/keepers for 0.15-1.43% per world (Ochre 655-886 min by hand on base) | Codex: O039 diff B; Lucas: away keepers on crew-proof cells / hint / drop from count |
| 20:43 | X025 | ready | opus/X025-6762a034 a5fe73d | 6762a034 | planet_smoke 5/5 with diff (Tidewell/Rime fail on base: prefab sites never build the hubs[] landmark); 291/291 tests, 0 overlaps | new landmark models unrendered (visuals = Codex); hubs 2+ still no spot | Codex: apply, render, add spots |
| 21:59 | X026 | ready | opus/X026-6762a034 b730c69 | 6762a034 | 2 five-world tours x 3 configs: parked grids kept (Anvil 77 MB); park_caches trim: Verdance static 1590 -> 1411 MB, grids 185 -> 20 MB, flat tour to tour; returns identical; 3/3 + 5 suites | grid re-read per world change not timed on Mac; 420k pieces is in-world (O053 open) | Codex: O053 diff + park_caches |
| 22:05 | X027 | pass | opus/X027-6762a034 6fe6d20 | 6762a034 | X003 packed + X004 worker: 95% autosave main pause 229 ms (X003 442, X004 225), sync 1.5 s, file 8.2 MB; 42/42 files byte-identical; 7/7 (1626 asserts) + 20 suites | SAVE_VERSION 8 vs bead13b2 | Codex: integrate X027 instead of X003+X004 |
| 21:48 | X028 | pass | opus/X028-6762a034 d32a3a7 | 6762a034 | water-save then wade onto islet: next save rescued; new hunk parks sled on a water load; Bellford state restored before check; 0 cut-off land >4096 cells on 5 worlds; Ochre islet rescued; 37/37 | in-session (no save) wade-onto-islet still stuck until reload | Codex: use X028_with_O222.diff (supersedes X001_with_O222) |
| 21:59 | X029 | ready | opus/X029-6762a034 84ac8ce | 6762a034 | card circuit 8 legs/80 s -> 4 legs/37.8 s with O069+O134; Thermal Lance opens 0 -> 1 globe place (Ferry Cut) with diff A; 17 suites | A hides Ferry Cut until the Lance (design trade); `_launch` reports success on a refused globe launch | Codex: take B, decide A |
| 22:40 | X030 | bounded-pass | opus/X030-6762a034 07c1e8d | 6762a034 | far clock reset makes step 0.267 s at 30/60 fps vs 0.25 at 72/144; fixed-beat diff: bales/cells/junk identical at 30/60/120/144; 4/4 + 384/384 | haul cash has run-to-run noise (sd 0.26%) at same fps, cause unknown; overlaps X005 lines | Codex: far-beat diff merged with X005 |

## Batch 23:06 UTC (2026-12-20): X011-X020 done; combined patch v2 has 0 new failures vs base

Codex brief still af9de094 (no O261+). Thread "Work Opus follow-ups X006-X010". Handoff: project file opus/HANDOFF_X011-X020_2026-12-20.md.

**For Codex first: X015 `tools/opus/x015/all_ready_v2.patch`** (opus/X015-6762a034 07c7a5d): 153 items on 6762a034 (X008 set + X011/X012/X013 fixes, X016 hunks, X017, O222+X001, X004, X005, X006, X007 reduced, X018; O166 out; X020 as a separate optional layer). GUT 3652/3659 (5 fails, all base) vs base 3651; check_exit 15/49 fail, all base (roundtrip and walk_input pass). O121's erased-game protection ported into O114's set sync (X016 found it dead in the merge: erased games came back).

| UTC | ID | state | branch and tested SHA | base | test counts and metric | risk or question | next action |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 20:1x | X011 | ready | opus/X011-6762a034 b524292 | 6762a034 | roundtrip 200 PASS alone and combined; test_opus_078 12/12, test_treasures 12/12, test_opus_x011 2/2 | O078 set songs.card_due in Tunes.find_first_cd (no card shown); moved to CdFinds._show_card | Codex: use O078_fixed.diff |
| 20:2x | X012 | ready | opus/X012-6762a034 101a111 | 6762a034 | walk_input 36/0 alone and combined; test_opus_x012 6/6; test_opus_081 7/7 | O081a _bale_first true near any bale; now only bales pressed on the ride just ended take E. Reads Patch._ejected_bale | Lucas/Codex: confirm E rule |
| 20:2x | X013 | ready (8/9) | opus/X013-6762a034 96102d6 | 6762a034 | 8 fixed diffs; 9 failing files 239/239 with all 8 | O114/O065b/O080/O042/O072 test pins updated with reasons; O071 text shortened (4 new strings untranslated); O039 diff B chosen; O166 HELD (opening promise rests on ~1 cube margin) | Lucas: O166, O039 B; Codex: O065b/O071 text |
| 21:4x | X014 | ready | opus/X014-6762a034 ea41c6f | 6762a034 | 2 fresh autoplay runs: bridge repaired 0.4-0.7 min after card; first hop 78.0/81.8; 15% gate 118.0/174.9 | run 1 lost ~74 min to far stations waiting on Parts while bot walked Lumi home (fixed in X019); dig step dead (detector dev-only) | Codex: apply autoplay_bellford_v2.diff |
| 23:0x | X015 | ready | opus/X015-6762a034 07c7a5d | 6762a034 | see top | X007 reduced (away/picker parts already in O169/O029/O236); X007 reconcile ordered after O135 drive settle (else double charge); X004 guard ported to json_bytes writer | Codex: review all_ready_v2.patch |
| 21:0x | X016 | measured | opus/X016-6762a034 dc28810 | 6762a034 | 13/14 pairs OK; 25 repro tests on combined | O121xO114 dead deletion protection (fixed in X015 port); O121xO110 stamp fix; O169 away_total NaN bound; O169xO123 relinked record (compiles, not run) | in v2 |
| 20:3x | X017 | ready | opus/X017-6762a034 c5f3be4 | 6762a034 | crew state hash identical 9/9 x 6 runs; search -12.6% steady, -24% bursts | test_opus_054 bound fails from O039's full-region survey (intended) | in v2 |
| 20:2x | X018 | ready | opus/X018-6762a034 d24c97b | 6762a034 | test_opus_x018 9/9 (base 2/9); 14 neighbour suites pass | same O231 rollback DUPLICATION for base gifts (up to 400 Parts), goal Parts, fare box, hex salvage, finder, Lumi levels, requests; gate receipt pays Parts once, world half again | in v2 |
| 23:0x | X019 | measured | opus/X019-6762a034 2eae859 | 6762a034 | 2 fresh runs: Finder bought 16.6/22.1, first Scoopie 85.8/95.8, station waits 3.4 min each, 15% gate 117.3/123.6 | builder_plans still never fires: bot buys the table within 0.3-2 min of Gantry; Parts no longer the blocker. Garden Row walk trap (run A, 31 min stuck, no time cap); sphere_chunk_job.gd:164 _wetness out-of-bounds once | Codex: apply after X014 diff; cap walk; check chunk job race |
| 20:3x | X020 | ready (diff) | opus/X020-6762a034 b000943 | 6762a034 | no player-reachable dig on base (detector dev-only); diff stops burying 0.45 parts/cell, removes E-dig/prompt/autoplay dig; save keys load | 9 tests pin digging (retire); walk_opening_spots digbale goal dev-only; after diff parts_found has one writer (scoop) | Lucas: refund Detector Coil/Signal Finder levels? |
