# Handoff | Fable queue group 9, F081 F082 F084 F086 F087 F090 (15 Dec 2026)

Branch `fable/verdance-F081-b153c3f`, base `codex/planet-one` b153c3f. New files only; no
production file, test, data table or save format was changed. Not merged, no PR.
F083, F085, F088 and F089 were not started here; another worker has them.

| ID | Commit | Result | Tests | Needs |
|---|---|---|---|---|
| F081 | be3ce7c | Crew-only players need 26 / 66 / 146 hexes for Scoopie 2 / Haul Bug 1 / Workshop; diggers a median of 5 / 9 / 17 | 5, 444 asserts | REJECTED by Lucas 15 Dec: no extra early Parts; finding help comes later from a scanner or Juno |
| F082 | 5b8fa4a | No defect: a buried part pays once in every dig / clear / save order | 3, 89 | none |
| F090 | b933250 | Parts ledger exact over a trip and back. Bug beside it: the rare-part signal saves an array index and never resumed on its own part (0 of 36) | 1 + 1 pending, 305 | Codex: save the part key in events.gd. Diff in F090.md |
| F087 | b933250 | No defect: a full crew sweep removes or duplicates nothing; it collects 10% of the Parts in the ground | 2, 2,157 | Design: nothing tells the player parts remain under clean ground |
| F084 | d96a9a1 | Open country 0 of 1,671 bad sites. Two gaps: parts are not re-checked when a building registers later; the detector lookup misses parts pushed 2+ hexes from their own hex | 3 + 1 pending, 3,039 | Codex: two small hooks in F084.md; one run of `--target-reach` on a real machine |
| F086 | f6c11c7 | No dead end: every chain step is 25 to 350 hexes of salvage from an empty pocket; the west bank holds the bridge 59 times over | 4, 34 | none |

Reusable: `systems/fable/f082/part_ledger.gd` (parts by stable key, claim once),
`tools/fable/f090/replay.gd` (three loads of one seed), `systems/fable/f084/part_sites.gd`
(audit, re-seat, stray lookup), `systems/fable/f086/parts_sinks.gd` (prices from the tables).

Run one suite: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_084.gd -gexit`.
Report lines: set `F081_REPORT=1`, `F084_REPORT=1`, `F086_REPORT=1`, `F087_REPORT=1`, `F090_REPORT=1`.

Not done or not known:
- The full test suite was not run; only the new suites.
- The game's `--target-reach` audit did not finish in 7 minutes headless in the cloud container.
- The events.gd finding was checked at the field level, not by running the Events node.
- The real Bellford buildings were not measured for F084; the blocks were test blocks.

## Added 15 Dec, later: F100

| F100 | see log | PRs 140, 143, 147 probed against codex/planet-one aca173e. Three verified issues, each with a tested patch in `tools/fable/f100/patches/`: 147's garden save cannot be read by an older build (reader-first patch); 143's held WREN lines are never released when the signal first rises at tier 2+; 140 conflicts with the staged bridge goals | 2 + 1 pending | Codex: apply or decline each patch. Details in F100.md |
| F099 | see log | Opening film under seven synthetic frame rhythms (not a Mac measurement): same order, one crash sound, one hand-off, one end. A 2.6 s frame could skip the crash, but the engine caps frames at 0.075 s | 5, 8,528 | none; optional two-line guard in F099.md |
