# Handoff: F061, F063 (done), F064, F065 (released)

Branch `fable/verdance-F061-702069b`, base `codex/planet-one` 702069bc. Never merged. No game
file is changed on this branch; everything is under `systems/fable/`, `tools/fable/`,
`tests/test_fable_06x.gd` and `docs/fable/`.

| ID | State | Where |
| --- | --- | --- |
| F061 | done | docs/fable/F061.md, tests/test_fable_061.gd (8 tests) |
| F062 | done by another worker | fable/verdance-F006-96cf7d7, ecc8142 |
| F063 | done | docs/fable/F063.md, tests/test_fable_063.gd (5 tests) |
| F064 | not started, free to take | real_ground.gd already gives dry path lengths between bases |
| F065 | not started, free to take | |

## Corrected on 15 Dec, 21:50Z

The first F061 and F063 reports put Garden Row across the Wend. It is on the home side. The
"west, east, west, east" finding and the `bellford.gd` proposal are withdrawn. See both reports.

## Waiting on Codex or Lucas

1. `far_yard.gd` `rocket_wanted()`: one line so a woken Garden Row never waits on the river
   (F061.md, finding 1; older saves only).
2. `bench_tiers.gd` `tier()`: grant an inferred tier's research (F061.md, finding 2; very old
   saves only).
3. The F036 thread also did F061 on `fable/verdance-F061-aca173e`, with a finding this branch
   does not have (rocket plans kept by ORDER_V4 saves). Read both.

## Reusable

- `systems/fable/f061/story_rig.gd`: the story to the first rocket on the game's own goal code,
  with snapshot, restore and Continue. `town_script` takes a Bellford subclass to try a rule.
  Garden Row is reached from the home bank.
- `tools/fable/f061/quest_search.gd` and `run.tscn`: the bounded state search and its reports.
- `systems/fable/f061/real_ground.gd`: the real starter ground and river in about 5 s.

## Not run

The full suite and `tools/check_planet_one.sh` were not run on this branch (it adds files only).
On the F001 branch the full suite's 55 failures in 11 files are the same on the untouched base.
