# Handoff | Fable queue F006 to F010 (Bot Fabricator, second half)

Branch: fable/verdance-F006-96cf7d7, base codex/planet-one 96cf7d7. Not merged, no PR. One report per task in docs/fable/.

| ID | Commit | Game change | Result |
|---|---|---|---|
| F006 | 5209783 | `tick()` ignores a nested call | Line already bounded on long frames; a listener stepping the line gave 2 robots per payment or ran to the fleet limit |
| F007 | 61b5029 | none (proposal) | Demand estimator matches or beats every fixed mix on three layouts |
| F008 | 5de4126 | none (proposal) | A blocked request starves the line; bounded backfill serves it |
| F009 | fc12803 | survey stamp in `tick()` and `_wire()` | Stale work answers after a new yard, the bridge or offscreen cleanup: 1.4 s to 0 |
| F010 | this commit | none | 480,000 random operations against a reference ledger, 0 divergences |

Production diff against the base: robots/fabricator/bot_fabricator.gd only, about 30 lines, in `tick()`, `_wire()` and one new function. F001-F005 edit the same file on fable/verdance-F001-e200112; the hunks are in different functions except `tick()`.

Tests on this branch: test_fable_006 8/8, 007 9/9, 008 7/7, 009 7/7, 010 2/2, test_bot_fabricator 66/66, test_crew_handoff 66/66. The full suite and tools/check_exit.sh were not run.

Decisions waiting on Lucas or Codex:
1. F007: wire the estimator behind an "auto balance" switch (one new saved flag)?
2. F008: adopt backfill, and with which stall time (300 s recommended)? Needs one status line.
3. F009: should a request whose job vanished while it waited for funds still be bought (today's pinned rule)?
4. F007 side finding: dispatch sends cleaners to a nearly finished yard.

## Added later: F035 (group 4 ID, taken as the lowest free one)

Done on the same branch. Report `docs/fable/F035.md`. The Bellford lane assignment is stable
(no head-on, rail, wrong-lane or reversal fault). Defect found: robots in the same lane drive
through each other on the bridge (`SphereBot._follow_span` ignores other robots). Fix is a
module, `systems/fable/f035/lane_headway.gd`, not wired: the proposed 6-line diff for
`planet/sphere/sphere_bot.gd` is in the report and waits on Codex. Tests
`tests/test_fable_035.gd`, 4 pass in about 90 s.

## Added later: F062 (group 7 ID, taken as the lowest free one)

Done on the same branch, no production change. Report `docs/fable/F062.md`. Price model
`systems/fable/f062/upgrade_gates.gd` (what a first level really needs), repurchase search
`systems/fable/f062/repurchase_search.gd` (75,000 steps, 0 faults). Open for Codex or Lucas:
the old-save grant can pass a row's maximum (3-line diff in the report), the shore hint names
Hover Jets at the broken bridge, and a dry walk round the river exists (matters for F063/F066).

## Stop point (15 Dec 2026, 21:30Z)

Branch head after this note. Done here: F006 to F010, F035, F062. F062 sits in the F061-F065
range of the F001 worker, who has been told; a claim stub for F063 was pushed and withdrawn,
nothing was started. This worker took no further ID: the only one without a report on any
fable branch was F094, which is in the F091-F095 worker's range. Nothing merged, no PR.
Full suite and `tools/check_exit.sh` were never run on this branch.
